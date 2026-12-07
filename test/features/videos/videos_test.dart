// Elian M. Ramirez Luciano 2019-7587
import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/videos/data/videos_repository.dart';
import 'package:billify/features/videos/domain/video_item.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object data, [int statusCode = 200]) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('VideoItem.fromJson', () {
    test('extrae ID de YouTube y genera miniatura oficial cuando falta', () {
      final item = VideoItem.fromJson({
        'id': 1,
        'titulo': 'Tutorial de Facturacion Electronica',
        'url': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        'descripcion': 'Guia paso a paso',
        'duracion': '04:30',
      });

      expect(item.id, 1);
      expect(item.youtubeId, 'dQw4w9WgXcQ');
      expect(
        item.thumbnailUrl,
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
      expect(item.duration, '04:30');
    });

    test('respeta miniatura personalizada y reconoce enlaces youtu.be', () {
      final item = VideoItem.fromJson({
        'id': 2,
        'titulo': 'Configuracion inicial',
        'video_url': 'https://youtu.be/abcdefghijk',
        'miniatura': 'https://cdn.billify.do/thumbs/video2.png',
      });

      expect(item.youtubeId, 'abcdefghijk');
      expect(item.thumbnailUrl, 'https://cdn.billify.do/thumbs/video2.png');
    });

    test('retorna youtubeId nulo para enlaces externos fuera de YouTube', () {
      final item = VideoItem.fromJson({
        'id': 3,
        'titulo': 'Webinar DGII',
        'url': 'https://dgii.gov.do/videos/charla.mp4',
      });

      expect(item.youtubeId, isNull);
      expect(item.thumbnailUrl, isNull);
    });
  });

  group('VideosRepository', () {
    test('list consulta pagina y parsea listado con total', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        expect(options.path, '/videos');
        expect(options.queryParameters['pagina'], 1);
        expect(
          options.queryParameters['por_pagina'],
          VideosRepository.pageSize,
        );

        return _jsonResponse({
          'total': 2,
          'videos': [
            {
              'id': 10,
              'titulo': 'Emitir factura tipo 31',
              'url': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
            },
            {
              'id': 11,
              'titulo': 'Consultar estado DGII',
              'url': 'https://youtu.be/abcdefghijk',
            },
          ],
        });
      });

      final repo = VideosRepository(dio);
      final page = await repo.list();

      expect(page.total, 2);
      expect(page.videos.length, 2);
      expect(page.videos.first.title, 'Emitir factura tipo 31');
      expect(page.videos.last.youtubeId, 'abcdefghijk');
    });

    test('propaga DioException ante fallo de red o servidor', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({'mensaje': 'Servicio no disponible'}, 503);
      });

      final repo = VideosRepository(dio);
      expect(() => repo.list(), throwsA(isA<DioException>()));
    });
  });
}
