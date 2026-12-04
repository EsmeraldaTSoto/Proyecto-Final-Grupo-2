import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/news/domain/news_article.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Una página de GET /noticias.
class NewsPage {
  const NewsPage({required this.articles, required this.total});

  final List<NewsArticle> articles;
  final int total;
}

/// Llamadas al API del módulo de noticias. Los errores salen como
/// DioException y las pantallas los traducen con ApiException.from.
class NewsRepository {
  const NewsRepository(this._dio);

  static const int pageSize = 10;

  final Dio _dio;

  Future<NewsPage> list({int page = 1}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.news,
      queryParameters: {'pagina': page, 'por_pagina': pageSize},
    );
    final data = response.data!;

    return NewsPage(
      articles: [
        for (final item in data['noticias'] as List)
          NewsArticle.fromJson(item as Map<String, dynamic>),
      ],
      total: int.tryParse('${data['total']}') ?? 0,
    );
  }

  Future<NewsArticle> detail(int id) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '${ApiEndpoints.news}/$id',
    );
    return NewsArticle.fromJson(
      response.data!['noticia'] as Map<String, dynamic>,
    );
  }
}

final newsRepositoryProvider = Provider<NewsRepository>(
  (ref) => NewsRepository(ref.watch(dioProvider)),
);
