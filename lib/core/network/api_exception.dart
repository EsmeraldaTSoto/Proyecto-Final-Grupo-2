import 'dart:io' show SocketException;

import 'package:dio/dio.dart';

//ana santana 2024-2153
sealed class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  /// Convierte cualquier error (DioException u otro) en un [ApiException].
  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) return fromDio(error);
    return const UnknownApiException();
  }

  static ApiException fromDio(DioException e, {bool hadToken = false}) {
    final existing = e.error;
    if (existing is ApiException) return existing;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const NetworkException(
          timedOut: true,
          message: 'La solicitud tardó demasiado. Intenta de nuevo.',
        );
      case DioExceptionType.connectionError:
        return const NetworkException(
          timedOut: false,
          message: 'Sin conexión. Revisa tu internet e intenta de nuevo.',
        );
      case DioExceptionType.badCertificate:
        return const NetworkException(
          timedOut: false,
          message: 'No se pudo establecer una conexión segura con el servidor.',
        );
      case DioExceptionType.cancel:
        return const UnknownApiException('La solicitud fue cancelada.');
      case DioExceptionType.badResponse:
        return _fromResponse(e.response, hadToken: hadToken);
      case DioExceptionType.unknown:
        if (existing is SocketException) {
          return const NetworkException(
            timedOut: false,
            message: 'Sin conexión. Revisa tu internet e intenta de nuevo.',
          );
        }
        return const UnknownApiException();
    }
  }

  static ApiException _fromResponse(
    Response<dynamic>? response, {
    required bool hadToken,
  }) {
    final status = response?.statusCode ?? 0;
    final apiMessage = _extractMessage(response?.data);

    if (status == 401) {
      if (hadToken && _extractCode(response?.data) != 'CLAVE_ACTUAL') {
        return const UnauthorizedException(
          sessionExpired: true,
          message: 'Tu sesión expiró. Inicia sesión de nuevo.',
        );
      }
      return UnauthorizedException(
        sessionExpired: false,
        message: apiMessage ?? 'Credenciales incorrectas.',
      );
    }

    if (status == 429) {
      final retryAfter = _parseRetryAfter(
        response?.headers.value('retry-after'),
      );
      final fallback = retryAfter == null
          ? 'Demasiadas solicitudes. Espera un momento e intenta de nuevo.'
          : 'Demasiadas solicitudes. Espera ${retryAfter.inSeconds} segundos '
                'e intenta de nuevo.';
      return RateLimitException(
        retryAfter: retryAfter,
        message: apiMessage ?? fallback,
      );
    }

    if (status == 400 || status == 422) {
      return ValidationException(
        apiMessage ?? 'Revisa los datos ingresados.',
        statusCode: status,
      );
    }

    if (status >= 500) {
      return ServerException(
        apiMessage ?? 'El servidor tuvo un problema. Intenta más tarde.',
        statusCode: status,
      );
    }

    return ServerException(
      apiMessage ?? 'No se pudo completar la solicitud.',
      statusCode: status,
    );
  }

  /// Busca un mensaje legible en el cuerpo de la respuesta.
  /// SUPUESTO: el API devuelve JSON con alguna de estas llaves. Ajustar según
  /// la documentación real del API.
  static String? _extractMessage(dynamic data) {
    if (data is Map) {
      for (final key in const [
        'message',
        'mensaje',
        'error',
        'detail',
        'detalle',
      ]) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
      return null;
    }
    if (data is String) {
      final text = data.trim();
      if (text.isNotEmpty && !text.startsWith('<') && text.length <= 200) {
        return text;
      }
    }
    return null;
  }

  static String? _extractCode(dynamic data) {
    if (data is Map) {
      final value = data['codigo'];
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  static Duration? _parseRetryAfter(String? value) {
    final seconds = int.tryParse(value ?? '');
    if (seconds == null || seconds < 0) return null;
    return Duration(seconds: seconds);
  }

  @override
  String toString() => message;
}

/// 401. [sessionExpired] es true si la petición llevaba token (la sesión
/// venció); es false en un login con credenciales incorrectas.
class UnauthorizedException extends ApiException {
  const UnauthorizedException({
    required this.sessionExpired,
    required String message,
  }) : super(message);

  final bool sessionExpired;
}

/// 429. [retryAfter] viene del header `Retry-After` si el API lo envía.
class RateLimitException extends ApiException {
  const RateLimitException({this.retryAfter, required String message})
    : super(message);

  final Duration? retryAfter;
}

/// Sin conexión o tiempo agotado.
class NetworkException extends ApiException {
  const NetworkException({required this.timedOut, required String message})
    : super(message);

  final bool timedOut;
}

/// 400 o 422: datos inválidos.
class ValidationException extends ApiException {
  const ValidationException(super.message, {this.statusCode});

  final int? statusCode;
}

/// Cualquier otro error devuelto por el servidor.
class ServerException extends ApiException {
  const ServerException(super.message, {this.statusCode});

  final int? statusCode;
}

class UnknownApiException extends ApiException {
  const UnknownApiException([
    super.message = 'Ocurrió un error inesperado. Intenta de nuevo.',
  ]);
}
