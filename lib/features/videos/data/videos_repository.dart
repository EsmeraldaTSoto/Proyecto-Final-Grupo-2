// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/videos/domain/video_item.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Página de resultados de GET /videos.
class VideosPage {
  const VideosPage({required this.videos, required this.total});

  final List<VideoItem> videos;
  final int total;
}

/// Llamadas al API del módulo de videos.
class VideosRepository {
  const VideosRepository(this._dio);

  static const int pageSize = 15;

  final Dio _dio;

  Future<VideosPage> list({int page = 1}) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.videos,
      queryParameters: {'pagina': page, 'por_pagina': pageSize},
    );

    final raw = response.data;
    final List items;
    final int total;

    if (raw is Map<String, dynamic>) {
      items =
          (raw['videos'] ?? raw['items'] ?? raw['data'] ?? const []) as List;
      total = int.tryParse('${raw['total']}') ?? items.length;
    } else if (raw is List) {
      items = raw;
      total = raw.length;
    } else {
      items = const [];
      total = 0;
    }

    return VideosPage(
      videos: [
        for (final item in items)
          if (item is Map<String, dynamic>) VideoItem.fromJson(item),
      ],
      total: total,
    );
  }
}

final videosRepositoryProvider = Provider<VideosRepository>(
  (ref) => VideosRepository(ref.watch(dioProvider)),
);
