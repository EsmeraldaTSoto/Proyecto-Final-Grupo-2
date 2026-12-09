import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/exchange_rates/data/exchange_rates_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => _handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  test('fetch envia monto, de y a y lee tasas y conversion', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
    dio.httpClientAdapter = _FakeAdapter((options) {
      expect(options.path, '/tasas');
      expect(options.queryParameters, {
        'monto': 100.0,
        'de': 'USD',
        'a': 'DOP',
      });
      return ResponseBody.fromString(
        jsonEncode({
          'ok': true,
          'base': 'DOP',
          'fuente': 'open.er-api.com',
          'actualizado': '2026-12-08T10:00:00Z',
          'tasas': [
            {'moneda': 'USD', 'nombre': 'Dólar', 'dop_por_unidad': 60.04},
          ],
          'conversion': {
            'monto': 100,
            'de': 'USD',
            'a': 'DOP',
            'resultado': 6004,
            'tasa': 60.04,
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    final rates = await ExchangeRatesRepository(dio)
        .fetch(amount: 100, from: 'USD', to: 'DOP');

    expect(rates.rates.single.currency, 'USD');
    expect(rates.rates.single.dopPerUnit, 60.04);
    expect(rates.source, 'open.er-api.com');
    expect(rates.conversion!.result, 6004);
  });

  test('fetch sin monto no envia parametros', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
    dio.httpClientAdapter = _FakeAdapter((options) {
      expect(options.queryParameters, isEmpty);
      return ResponseBody.fromString(
        jsonEncode({'ok': true, 'tasas': []}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    final rates = await ExchangeRatesRepository(dio).fetch();

    expect(rates.rates, isEmpty);
    expect(rates.conversion, isNull);
  });
}
