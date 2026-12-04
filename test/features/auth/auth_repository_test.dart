// Esmeralda Soto 2024-1861

import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/network/auth_interceptor.dart';
import 'package:billify/features/auth/data/auth_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/in_memory_token_storage.dart';

const String _studentId = '20240000';

class _Harness {
  _Harness(
    ResponseBody Function(RequestOptions options) handler, {
    String? token,
  }) : storage = InMemoryTokenStorage(token),
       adapter = FakeAdapter(handler) {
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

  final InMemoryTokenStorage storage;
  final FakeAdapter adapter;
  late final AuthRepository repository;
}

void main() {
  test('login correcto devuelve token, bandera y usuario', () async {
    final h = _Harness(
      (_) => jsonResponse({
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
      email: 'juan@correo.com',
      password: 'secreto123',
    );

    expect(result.token, '20240000.abc123');
    expect(result.mustChangePassword, isTrue);
    expect(result.user?.fullName, 'Juan Pérez');
    expect(h.adapter.lastRequest?.path, ApiEndpoints.login);
    expect(h.adapter.lastRequest?.headers['Authorization'], _studentId);
  });

  test('login con clave incorrecta lanza 401 sin cerrar sesión', () async {
    final h = _Harness(
      (_) => jsonResponse({
        'ok': false,
        'error': 'Correo o clave incorrectos',
        'codigo': 'CREDENCIALES',
      }, 401),
    );

    expect(
      () => h.repository.login(email: 'a@b.com', password: 'mala'),
      throwsA(
        isA<UnauthorizedException>()
            .having((e) => e.sessionExpired, 'sessionExpired', isFalse)
            .having((e) => e.message, 'message', 'Correo o clave incorrectos'),
      ),
    );
  });

  test('registro con correo repetido muestra el mensaje del API', () async {
    final h = _Harness(
      (_) => jsonResponse({'ok': false, 'error': 'El correo ya existe'}, 409),
    );

    expect(
      () => h.repository.register(
        email: 'juan@correo.com',
        firstName: 'Juan',
        lastName: 'Pérez',
        password: 'secreto123',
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
      (_) => jsonResponse({'ok': true, 'clave_temporal': 'Xy7kP2qa'}, 200),
    );

    expect(await h.repository.resetPassword('juan@correo.com'), 'Xy7kP2qa');
  });

  test('cambiar clave con clave temporal no envía "actual"', () async {
    final h = _Harness(
      (_) => jsonResponse({'ok': true}, 200),
      token: 'tok.123',
    );

    await h.repository.changePassword(newPassword: 'nueva123');

    final body = h.adapter.lastRequest?.data as Map<dynamic, dynamic>;
    expect(body, {'nueva': 'nueva123'});
    expect(h.adapter.lastRequest?.headers['Authorization'], 'tok.123');
  });

  test('cambiar clave normal envía "actual" y "nueva"', () async {
    final h = _Harness(
      (_) => jsonResponse({'ok': true}, 200),
      token: 'tok.123',
    );

    await h.repository.changePassword(
      currentPassword: 'vieja123',
      newPassword: 'nueva123',
    );

    final body = h.adapter.lastRequest?.data as Map<dynamic, dynamic>;
    expect(body, {'actual': 'vieja123', 'nueva': 'nueva123'});
  });

  test('me acepta el usuario con o sin envoltorio', () async {
    final wrapped = _Harness(
      (_) => jsonResponse({
        'ok': true,
        'usuario': {'id': 'u1', 'nombre': 'Ana', 'apellido': 'Gil'},
      }, 200),
      token: 'tok.123',
    );
    final unwrapped = _Harness(
      (_) => jsonResponse({
        'id': 'u2',
        'nombre': 'Luis',
        'apellido': 'Mora',
        'foto_url': 'https://example.test/f.jpg',
      }, 200),
      token: 'tok.123',
    );

    expect((await wrapped.repository.me()).fullName, 'Ana Gil');
    final user = await unwrapped.repository.me();
    expect(user.fullName, 'Luis Mora');
    expect(user.photoUrl, 'https://example.test/f.jpg');
  });
}
