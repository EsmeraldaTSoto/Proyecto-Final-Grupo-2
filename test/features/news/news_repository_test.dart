import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/features/news/data/news_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

void main() {
  NewsRepository build(FakeAdapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    return NewsRepository(dio);
  }

  test('lee una página de noticias', () async {
    final adapter = FakeAdapter(
      (_) => jsonResponse({
        'ok': true,
        'total': 50,
        'noticias': [
          {
            'id': 10,
            'titulo': 'Nuevos plazos',
            'descripcion': 'Resumen',
            'imagen': null,
            'fecha': '2026-11-30T13:05:31',
            'url': 'https://example.test/nota',
          },
        ],
      }, 200),
    );

    final page = await build(adapter).list(page: 2);

    expect(page.total, 50);
    expect(page.articles.single.imageUrl, isNull);
    expect(page.articles.single.publishedAt, DateTime(2026, 11, 30, 13, 5, 31));
    expect(adapter.lastRequest?.queryParameters, {
      'pagina': 2,
      'por_pagina': NewsRepository.pageSize,
    });
  });

  test('el detalle trae el contenido', () async {
    final adapter = FakeAdapter(
      (_) => jsonResponse({
        'ok': true,
        'noticia': {'id': 10, 'titulo': 'Nuevos plazos', 'contenido': 'Texto'},
      }, 200),
    );

    final article = await build(adapter).detail(10);

    expect(article.content, 'Texto');
    expect(adapter.lastRequest?.path, '${ApiEndpoints.news}/10');
  });
}
