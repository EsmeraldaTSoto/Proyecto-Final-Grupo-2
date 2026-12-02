import 'dart:typed_data';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/network/auth_interceptor.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const String studentId = '2024-2153_test';

class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async {
    token = value;
  }

  @override
  Future<void> delete() async {
    token = null;
  }
}

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  RequestOptions? lastRequest;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    lastRequest = options;
    return _handler(options);
  }
}

ResponseBody jsonResponse(
  String body,
  int status, {
  Map<String, List<String>>? headers,
}) {
  return ResponseBody.fromString(
    body,
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...?headers,
    },
  );
}

class Harness {
  Harness({
    String? token,
    required Future<ResponseBody> Function(RequestOptions options) handler,
  }) : storage = InMemoryTokenStorage(token),
       adapter = FakeAdapter(handler) {
    dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        tokenStorage: storage,
        studentId: studentId,
        onUnauthorized: () async {
          unauthorizedCalls++;
        },
      ),
    );
  }

  final InMemoryTokenStorage storage;
  final FakeAdapter adapter;
  late final Dio dio;
  int unauthorizedCalls = 0;

  String? get sentAuthorization =>
      adapter.lastRequest?.headers[AuthInterceptor.authorizationHeader]
          as String?;

  Future<ApiException> errorOfGet() async {
    try {
      await dio.get<dynamic>('/ping');
    } on DioException catch (e) {
      return e.error as ApiException;
    }
    fail('Se esperaba un DioException');
  }
}

void main() {
  group('AuthInterceptor', () {
    test('sin token envía la matrícula en Authorization', () async {
      final h = Harness(handler: (_) async => jsonResponse('{}', 200));

      await h.dio.get<dynamic>('/ping');

      expect(h.sentAuthorization, studentId);
    });

    test('con token envía el token tal cual, sin "Bearer"', () async {
      final h = Harness(
        token: 'tok123',
        handler: (_) async => jsonResponse('{}', 200),
      );

      await h.dio.get<dynamic>('/ping');

      expect(h.sentAuthorization, 'tok123');
      expect(h.sentAuthorization, isNot(startsWith('Bearer')));
    });

    test(
      '401 con token: borra el token, avisa a la sesión y marca expirada',
      () async {
        final h = Harness(
          token: 'tok123',
          handler: (_) async => jsonResponse('{"message":"vencido"}', 401),
        );

        final error = await h.errorOfGet();

        expect(error, isA<UnauthorizedException>());
        expect((error as UnauthorizedException).sessionExpired, isTrue);
        expect(h.storage.token, isNull);
        expect(h.unauthorizedCalls, 1);
      },
    );

    test('401 sin token (login fallido): no cierra sesión', () async {
      final h = Harness(
        handler: (_) async =>
            jsonResponse('{"message":"Clave incorrecta"}', 401),
      );

      final error = await h.errorOfGet();

      expect(error, isA<UnauthorizedException>());
      expect((error as UnauthorizedException).sessionExpired, isFalse);
      expect(error.message, 'Clave incorrecta');
      expect(h.unauthorizedCalls, 0);
    });

    test(
      '429 produce RateLimitException con la espera de Retry-After',
      () async {
        final h = Harness(
          handler: (_) async => jsonResponse(
            '{}',
            429,
            headers: {
              'retry-after': ['30'],
            },
          ),
        );

        final error = await h.errorOfGet();

        expect(error, isA<RateLimitException>());
        expect(
          (error as RateLimitException).retryAfter,
          const Duration(seconds: 30),
        );
      },
    );

    test('sin conexion produce NetworkException', () async {
      final h = Harness(
        handler: (options) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        ),
      );

      final error = await h.errorOfGet();

      expect(error, isA<NetworkException>());
      expect((error as NetworkException).timedOut, isFalse);
    });

    test('500 produce ServerException con el codigo', () async {
      final h = Harness(handler: (_) async => jsonResponse('{}', 500));

      final error = await h.errorOfGet();

      expect(error, isA<ServerException>());
      expect((error as ServerException).statusCode, 500);
    });

    test('422 produce ValidationException con el mensaje del API', () async {
      final h = Harness(
        handler: (_) async => jsonResponse('{"message":"RNC invalido"}', 422),
      );

      final error = await h.errorOfGet();

      expect(error, isA<ValidationException>());
      expect(error.message, 'RNC invalido');
    });
  });
}
