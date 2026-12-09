import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:billify/features/invoices/presentation/debit_note_dialog.dart';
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
  const input = DebitNoteInput(
    reason: 'Recargo por pago tardío',
    description: 'Recargo por mora',
    amount: 100,
    itbisRate: 18,
  );

  test('toJson arma una correccion de montos con la ubicacion', () {
    final body = input.toJson(latitude: 18.4, longitude: -69.9);

    expect(body['codigo_modificacion'], 3);
    expect(body['latitud'], 18.4);
    expect(body['longitud'], -69.9);
    final item = (body['items'] as List).single as Map;
    expect(item['precio_unitario'], 100);
    expect(item['tasa_itbis'], 18);
    expect(item['cantidad'], 1);
  });

  test(
    'issueDebitNote llama a nota-debito y devuelve el id de la nota',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((options) {
        expect(options.method, 'POST');
        expect(options.path, '/facturas/f1/nota-debito');
        expect((options.data as Map)['motivo'], 'Recargo por pago tardío');
        return ResponseBody.fromString(
          jsonEncode({
            'ok': true,
            'nota': {'id': 'n7', 'tipo_ecf': '33'},
          }),
          201,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final id = await InvoicesRepository(dio)
          .issueDebitNote('f1', input.toJson(latitude: 18.4, longitude: -69.9));

      expect(id, 'n7');
    },
  );
}
