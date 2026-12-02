// Esmeralda Soto 2024-1861
import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/network/auth_interceptor.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:billify/features/auth/data/auth_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const String _studentId = '20240000';

class _MemoryTokenStorage implements TokenStorage {
  _MemoryTokenStorage([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> delete() async => token = null;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  RequestOptions? lastRequest;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
      RequestOptions options,
      Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture,
      ) async {
    lastRequest = options;
    return _handler(options);
  }
}

ResponseBody _json(Map<String, dynamic> body, int status) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _Harness {
  _Harness(
      ResponseBody Function(RequestOptions options) handler, {
        String? token,
      }) : storage = _MemoryTokenStorage(token),
        adapter = _FakeAdapter(handler) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        tokenStorage: storage,
        studentId: _studentId,
        onUnauthorized: () async {},
      ),
    );
    repository = AuthRepository(dio);
  }

  final _MemoryTokenStorage storage;
  final _FakeAdapter adapter;
  late final AuthRepository repository;
}

void main() {
  test('login correcto devuelve token, bandera y usuario', () async {
    final h = _Harness(
          (_) => _json({
        'ok': true,
        'token': '20240000.abc123',
        'expira': '2026-12-10T12:00:00Z',
        'debe_cambiar_clave': true,
        'usuario': {
          'id': 'u1',
          'correo': 'juan@correo.com',
          'nombre': 'Juan',
          'apellido': 'Pérez',
          'matricula': '20240000',
        },
      }, 200),
    );

    final result = await h.repository.login(
      correo: 'juan@correo.com',
      clave: 'secreto123',
    );

    expect(result.token, '20240000.abc123');
    expect(result.debeCambiarClave, isTrue);
    expect(result.usuario?.nombreCompleto, 'Juan Pérez');
    expect(h.adapter.lastRequest?.path, ApiEndpoints.login);
    expect(h.adapter.lastRequest?.headers['Authorization'], _studentId);
  });

  test('login con clave incorrecta lanza 401 sin cerrar sesión', () async {
    final h = _Harness(
          (_) => _json({
        'ok': false,
        'error': 'Correo o clave incorrectos',
        'codigo': 'CREDENCIALES',
      }, 401),
    );

    expect(
          () => h.repository.login(correo: 'a@b.com', clave: 'mala'),
      throwsA(
        isA<UnauthorizedException>()
            .having((e) => e.sessionExpired, 'sessionExpired', isFalse)
            .having((e) => e.message, 'message', 'Correo o clave incorrectos'),
      ),
    );
  });

  test('registro con correo repetido muestra el mensaje del API', () async {
    final h = _Harness(
          (_) => _json({'ok': false, 'error': 'El correo ya existe'}, 409),
    );

    expect(
          () => h.repository.register(
        correo: 'juan@correo.com',
        nombre: 'Juan',
        apellido: 'Pérez',
        clave: 'secreto123',
      ),
      throwsA(
        isA<ServerException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.message, 'message', 'El correo ya existe'),
      ),
    );
  });

  test('recuperar clave devuelve la clave temporal', () async {
    final h = _Harness(
          (_) => _json({'ok': true, 'clave_temporal': 'Xy7kP2qa'}, 200),
    );

    expect(await h.repository.resetPassword('juan@correo.com'), 'Xy7kP2qa');
  });

  test('cambiar clave con clave temporal no envía "actual"', () async {
    final h = _Harness((_) => _json({'ok': true}, 200), token: 'tok.123');

    await h.repository.changePassword(nueva: 'nueva123');

    final body = h.adapter.lastRequest?.data as Map<dynamic, dynamic>;
    expect(body, {'nueva': 'nueva123'});
    expect(h.adapter.lastRequest?.headers['Authorization'], 'tok.123');
  });

  test('cambiar clave normal envía "actual" y "nueva"', () async {
    final h = _Harness((_) => _json({'ok': true}, 200), token: 'tok.123');

    await h.repository.changePassword(actual: 'vieja123', nueva: 'nueva123');

    final body = h.adapter.lastRequest?.data as Map<dynamic, dynamic>;
    expect(body, {'actual': 'vieja123', 'nueva': 'nueva123'});
  });

  test('me acepta el usuario con o sin envoltorio', () async {
    final conEnvoltorio = _Harness(
          (_) => _json({
        'ok': true,
        'usuario': {'id': 'u1', 'nombre': 'Ana', 'apellido': 'Gil'},
      }, 200),
      token: 'tok.123',
    );
    final sinEnvoltorio = _Harness(
          (_) => _json({
        'id': 'u2',
        'nombre': 'Luis',
        'apellido': 'Mora',
        'foto_url': 'https://example.test/f.jpg',
      }, 200),
      token: 'tok.123',
    );

    expect((await conEnvoltorio.repository.me()).nombreCompleto, 'Ana Gil');
    final user = await sinEnvoltorio.repository.me();
    expect(user.nombreCompleto, 'Luis Mora');
    expect(user.fotoUrl, 'https://example.test/f.jpg');
  });
}
