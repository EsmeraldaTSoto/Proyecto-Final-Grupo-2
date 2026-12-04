// Esmeralda Soto 2024-1861
import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/auth/data/api_guard.dart';
import 'package:billify/features/auth/domain/auth_models.dart';
import 'package:dio/dio.dart';

/// Llamadas del módulo I: registro, login, recuperar y cambiar clave,
/// cerrar sesión y usuario actual.
class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  /// `POST /usuarios` (auth: matrícula). 201 / 409 correo existe / 422.
  Future<AppUser> register({
    required String email,
    required String firstName,
    required String lastName,
    required String password,
  }) {
    return guardApi(() async {
      final res = await _dio.post<dynamic>(
        ApiEndpoints.register,
        data: {
          'correo': email,
          'nombre': firstName,
          'apellido': lastName,
          'clave': password,
        },
      );
      final user = bodyAsMap(res)['usuario'];
      if (user is! Map<String, dynamic>) throw const UnknownApiException();
      return AppUser.fromJson(user);
    });
  }

  /// `POST /auth/login` (auth: matrícula). 401 si correo o clave fallan.
  Future<LoginResult> login({required String email, required String password}) {
    return guardApi(() async {
      final res = await _dio.post<dynamic>(
        ApiEndpoints.login,
        data: {'correo': email, 'clave': password},
      );
      final body = bodyAsMap(res);
      final token = body['token'];
      if (token is! String || token.isEmpty) throw const UnknownApiException();
      final user = body['usuario'];
      return LoginResult(
        token: token,
        mustChangePassword: body['debe_cambiar_clave'] == true,
        expiresAt: DateTime.tryParse('${body['expira'] ?? ''}'),
        user: user is Map<String, dynamic> ? AppUser.fromJson(user) : null,
      );
    });
  }

  /// `POST /auth/reset` (auth: matrícula). Devuelve la clave temporal
  /// (1 hora, un solo uso). 404 si el correo no existe.
  Future<String> resetPassword(String email) {
    return guardApi(() async {
      final res = await _dio.post<dynamic>(
        ApiEndpoints.recoverPassword,
        data: {'correo': email},
      );
      final temporary = bodyAsMap(res)['clave_temporal'];
      if (temporary is! String || temporary.isEmpty) {
        throw const UnknownApiException();
      }
      return temporary;
    });
  }

  /// `POST /auth/cambiar-clave` (auth: token). `actual` no se envía si la
  /// sesión se abrió con una clave temporal.
  Future<void> changePassword({
    String? currentPassword,
    required String newPassword,
  }) {
    return guardApi(() async {
      await _dio.post<dynamic>(
        ApiEndpoints.changePassword,
        data: {
          'nueva': newPassword,
          if (currentPassword != null && currentPassword.isNotEmpty)
            'actual': currentPassword,
        },
      );
    });
  }

  /// `POST /auth/logout` (auth: token). Invalida el token en el servidor.
  Future<void> logout() {
    return guardApi(() async {
      await _dio.post<dynamic>(ApiEndpoints.logout);
    });
  }

  /// `GET /auth/me` (auth: token). Acepta `{usuario: {...}}` o el objeto
  /// directo.
  Future<AppUser> me() {
    return guardApi(() async {
      final res = await _dio.get<dynamic>(ApiEndpoints.me);
      final body = bodyAsMap(res);
      final user = body['usuario'];
      return AppUser.fromJson(user is Map<String, dynamic> ? user : body);
    });
  }
}
