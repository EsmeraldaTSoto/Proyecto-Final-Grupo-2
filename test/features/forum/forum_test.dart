// Elian M. Ramirez Luciano 2019-7587
import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/forum/data/forum_repository.dart';
import 'package:billify/features/forum/domain/forum_post.dart';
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
  group('Modelos de Foro', () {
    test('ForumPost.fromJson parsea IDs numericos o de texto y respuestas', () {
      final post = ForumPost.fromJson({
        'id': 'preg-12',
        'titulo': 'Como configurar certificado digital?',
        'contenido': 'Necesito ayuda con el archivo .p12',
        'usuario': {'nombre': 'Elian Ramirez'},
        'creado': '2026-12-07T10:30:00Z',
        'respuestas': [
          {
            'id': 3,
            'contenido': 'Debes subirlo en el apartado de Empresa.',
            'autor': 'Ana Santana',
          },
        ],
      });

      expect(post.id, 'preg-12');
      expect(post.title, 'Como configurar certificado digital?');
      expect(post.author, 'Elian Ramirez');
      expect(post.repliesCount, 1);
      expect(post.replies.first.id, '3');
      expect(post.replies.first.author, 'Ana Santana');
    });

    test('ForumPostInput.toJson recorta espacios en titulo y contenido', () {
      const input = ForumPostInput(
        title: '  Consulta sobre e-NCF  ',
        content: '  Cual es el limite en TesteCF?  ',
      );

      expect(input.toJson(), {
        'titulo': 'Consulta sobre e-NCF',
        'contenido': 'Cual es el limite en TesteCF?',
      });
    });
  });

  group('ForumRepository', () {
    test('list envia parametros de busqueda y paginacion', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        expect(options.path, '/foro/preguntas');
        expect(options.queryParameters['q'], 'ITBIS');
        expect(options.queryParameters['pagina'], 2);
        expect(options.queryParameters['por_pagina'], ForumRepository.pageSize);

        return _jsonResponse({
          'total': 1,
          'preguntas': [
            {
              'id': 5,
              'titulo': 'Calculo de ITBIS exento',
              'contenido': 'Detalle de productos exentos',
              'total_respuestas': 4,
            },
          ],
        });
      });

      final repo = ForumRepository(dio);
      final page = await repo.list(query: 'ITBIS', page: 2);

      expect(page.total, 1);
      expect(page.posts.length, 1);
      expect(page.posts.first.id, '5');
      expect(page.posts.first.repliesCount, 4);
    });

    test('detail combina pregunta y lista externa de respuestas', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        expect(options.path, '/foro/preguntas/8');
        return _jsonResponse({
          'pregunta': {
            'id': 8,
            'titulo': 'Error 429 al emitir',
            'contenido': 'Me sale limite de emisiones',
          },
          'respuestas': [
            {'id': 1, 'contenido': 'Espera un minuto entre lotes.'},
            {'id': 2, 'contenido': 'El limite es 10 facturas por minuto.'},
          ],
        });
      });

      final repo = ForumRepository(dio);
      final post = await repo.detail('8');

      expect(post.id, '8');
      expect(post.replies.length, 2);
      expect(post.repliesCount, 2);
    });

    test('createPost y createReply envian payload POST esperado', () async {
      final sentPayloads = List.empty(growable: true);
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        expect(options.method, 'POST');
        sentPayloads.add({
          'path': options.path,
          'data': options.data,
        });
        return _jsonResponse({'ok': true}, 201);
      });

      final repo = ForumRepository(dio);
      await repo.createPost(
        const ForumPostInput(title: 'Nueva duda', content: 'Cuerpo consulta'),
      );
      await repo.createReply('15', '  Respuesta util  ');

      expect(sentPayloads[0]['path'], '/foro/preguntas');
      expect(sentPayloads[0]['data'], {
        'titulo': 'Nueva duda',
        'contenido': 'Cuerpo consulta',
      });
      expect(sentPayloads[1]['path'], '/foro/preguntas/15/respuestas');
      expect(sentPayloads[1]['data'], {'contenido': 'Respuesta util'});
    });

    test('propaga DioException ante error del servidor', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({'mensaje': 'Error interno'}, 500);
      });

      final repo = ForumRepository(dio);
      expect(() => repo.list(), throwsA(isA<DioException>()));
    });
  });
}
