import 'package:billify/core/config/app_config.dart';
import 'package:billify/core/network/auth_interceptor.dart';
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

//ana santana 2024-2153

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      sendTimeout: AppConfig.sendTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
      headers: {'Accept': Headers.jsonContentType},
    ),
  );

  dio.interceptors.add(
    AuthInterceptor(
      tokenStorage: ref.watch(tokenStorageProvider),
      studentId: AppConfig.studentId,
      onUnauthorized: () =>
          ref.read(sessionProvider.notifier).handleSessionExpired(),
    ),
  );

  if (kDebugMode) {
    dio.interceptors.add(_RequestLogInterceptor());
  }

  return dio;
});

/// Registro solo en debug. Imprime método, ruta, estado y duración.
/// No imprime headers (por el token), cuerpos (por las claves) ni query.
class _RequestLogInterceptor extends Interceptor {
  static const String _startKey = 'started_at_ms';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _log(response.requestOptions, '${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final status = err.response?.statusCode;
    _log(err.requestOptions, status != null ? '$status' : err.type.name);
    handler.next(err);
  }

  void _log(RequestOptions options, String result) {
    final start = options.extra[_startKey] as int?;
    final elapsed = start == null
        ? '?'
        : '${DateTime.now().millisecondsSinceEpoch - start}';
    debugPrint(
      '[API] ${options.method} ${options.path} -> $result ($elapsed ms)',
    );
  }
}
