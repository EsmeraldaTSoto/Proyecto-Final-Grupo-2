// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_exception.dart';
import 'package:dio/dio.dart';

/// Ejecuta [action] y convierte cualquier error de Dio en un [ApiException].
Future<T> guardApi<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on DioException catch (e) {
    throw ApiException.from(e);
  }
}

/// Devuelve el cuerpo JSON como mapa (vacío si no lo es).
Map<String, dynamic> bodyAsMap(Response<dynamic> response) {
  final data = response.data;
  return data is Map<String, dynamic> ? data : <String, dynamic>{};
}
