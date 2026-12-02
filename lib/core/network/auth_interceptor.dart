import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:dio/dio.dart';

typedef UnauthorizedCallback = Future<void> Function();

/// - Sin token guardado: envía `Authorization: MATRÍCULA`.
/// - Con token guardado: envía `Authorization: TOKEN` (sin "Bearer").
/// - 401 con token: borra el token y avisa a la sesión.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._tokenStorage,
    required this._studentId,
    required this._onUnauthorized,
  });

  static const String authorizationHeader = 'Authorization';
  static const String _hadTokenKey = 'had_token';

  final TokenStorage _tokenStorage;
  final String _studentId;
  final UnauthorizedCallback _onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    String? token;
    try {
      token = await _tokenStorage.read();
    } catch (_) {
      token = null;
    }
    final hasToken = token != null && token.isNotEmpty;
    options.headers[authorizationHeader] = hasToken ? token : _studentId;
    options.extra[_hadTokenKey] = hasToken;
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final hadToken = err.requestOptions.extra[_hadTokenKey] == true;
    final apiError = ApiException.fromDio(err, hadToken: hadToken);

    if (apiError is UnauthorizedException && apiError.sessionExpired) {
      try {
        await _tokenStorage.delete();
      } catch (_) {}
      try {
        await _onUnauthorized();
      } catch (_) {}
    }

    handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: apiError,
        stackTrace: err.stackTrace,
        message: apiError.message,
      ),
    );
  }
}
