import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Adaptador HTTP falso: responde con [handler] sin salir a la red y guarda
/// la última petición en [lastRequest].
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this._handler);

  final FutureOr<ResponseBody> Function(RequestOptions options) _handler;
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
    return await _handler(options);
  }
}

/// Respuesta JSON. [body] puede ser un String ya codificado o un Map/List.
ResponseBody jsonResponse(
  Object body,
  int status, {
  Map<String, List<String>>? headers,
}) {
  return ResponseBody.fromString(
    body is String ? body : jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...?headers,
    },
  );
}
