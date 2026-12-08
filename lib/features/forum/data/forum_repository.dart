// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/forum/domain/forum_post.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Página de resultados de GET /foro/preguntas.
class ForumPage {
  const ForumPage({required this.posts, required this.total});

  final List<ForumPost> posts;
  final int total;
}

/// Llamadas al API del módulo de foro.
class ForumRepository {
  const ForumRepository(this._dio);

  static const int pageSize = 15;

  final Dio _dio;

  Future<ForumPage> list({String query = '', int page = 1}) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.forumPosts,
      queryParameters: {
        if (query.isNotEmpty) 'q': query,
        'pagina': page,
        'por_pagina': pageSize,
      },
    );
    final raw = response.data;
    final List items;
    final int total;

    if (raw is Map<String, dynamic>) {
      items =
          (raw['preguntas'] ?? raw['items'] ?? raw['data'] ?? const []) as List;
      total = int.tryParse('${raw['total']}') ?? items.length;
    } else if (raw is List) {
      items = raw;
      total = raw.length;
    } else {
      items = const [];
      total = 0;
    }

    return ForumPage(
      posts: [
        for (final item in items)
          if (item is Map<String, dynamic>) ForumPost.fromJson(item),
      ],
      total: total,
    );
  }

  Future<ForumPost> detail(String id) async {
    final encodedId = Uri.encodeComponent(id);
    final response = await _dio.get<dynamic>(
      '${ApiEndpoints.forumPosts}/$encodedId',
    );
    final raw = response.data;
    if (raw is Map<String, dynamic>) {
      final postMap = raw['pregunta'] is Map<String, dynamic>
          ? raw['pregunta'] as Map<String, dynamic>
          : raw;
      final post = ForumPost.fromJson(postMap);
      if (post.replies.isEmpty && raw['respuestas'] is List) {
        final replies = [
          for (final item in raw['respuestas'] as List)
            if (item is Map<String, dynamic>) ForumReply.fromJson(item),
        ];
        return post.copyWith(replies: replies, repliesCount: replies.length);
      }
      return post;
    }
    throw StateError('Respuesta inesperada del servidor.');
  }

  Future<void> createPost(ForumPostInput input) async {
    await _dio.post<dynamic>(ApiEndpoints.forumPosts, data: input.toJson());
  }

  Future<void> createReply(String postId, String content) async {
    final encodedId = Uri.encodeComponent(postId);
    await _dio.post<dynamic>(
      '${ApiEndpoints.forumPosts}/$encodedId/respuestas',
      data: {'contenido': content.trim()},
    );
  }
}

final forumRepositoryProvider = Provider<ForumRepository>(
  (ref) => ForumRepository(ref.watch(dioProvider)),
);
