import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/invoicing/data/invoicing_repository.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/products/domain/product.dart';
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

ResponseBody _json(Object data) => ResponseBody.fromString(
  jsonEncode(data),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

InvoicingRepository _repo(ResponseBody Function(RequestOptions) handler) {
  final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
  dio.httpClientAdapter = _FakeAdapter(handler);
  return InvoicingRepository(dio);
}

void main() {
  const product = Product(id: 'p1', name: 'Mouse', price: 100, itbisRate: 18);
  const draft = InvoiceDraft(
    items: [InvoiceDraftItem(product: product, quantity: 2, discount: 10)],
    latitude: 18.4,
    longitude: -69.9,
    notes: 'nota',
  );

  test('checkInvoiceStatus consulta /facturas/{id}/estado', () async {
    final repo = _repo((options) {
      expect(options.method, 'GET');
      expect(options.path, '/facturas/abc/estado');
      return _json({
        'ok': true,
        'ncf': 'E310000000001',
        'track_id': 't-1',
        'estado_dgii': 'aceptado',
        'es_final': true,
        'mensaje_dgii': 'Aceptado por DGII',
      });
    });

    final result = await repo.checkInvoiceStatus('abc');

    expect(result.invoiceId, 'abc');
    expect(result.encf, 'E310000000001');
    expect(result.status, InvoiceEmissionStatus.accepted);
    expect(result.isFinal, isTrue);
    expect(result.message, 'Aceptado por DGII');
  });

  test('checkInvoiceStatus deja en polling mientras siga enviado', () async {
    final repo = _repo(
      (_) => _json({'ok': true, 'estado_dgii': 'enviado', 'es_final': false}),
    );

    final result = await repo.checkInvoiceStatus('abc');

    expect(result.isFinal, isFalse);
  });

  test('calculate envia items sin ubicacion y lee el calculo', () async {
    final repo = _repo((options) {
      expect(options.method, 'POST');
      expect(options.path, '/facturas/calcular');
      final body = options.data as Map<String, dynamic>;
      expect(body.containsKey('latitud'), isFalse);
      expect(body.containsKey('notas'), isFalse);
      expect((body['items'] as List).single['descuento'], 10);
      return _json({
        'ok': true,
        'calculo': {
          'descuentos': 10,
          'subtotal': 190,
          'total_itbis': 34.2,
          'total': 224.2,
          'valida_para_emitir': true,
          'avisos': ['Sin RNC: se emite como consumidor final'],
        },
      });
    });

    final calc = await repo.calculate(draft);

    expect(calc.subtotal, 190);
    expect(calc.totalItbis, 34.2);
    expect(calc.total, 224.2);
    expect(calc.discounts, 10);
    expect(calc.validForEmission, isTrue);
    expect(calc.warnings, hasLength(1));
  });

  test('calculate respeta valida_para_emitir en false', () async {
    final repo = _repo(
      (_) => _json({
        'ok': true,
        'calculo': {'total': 0, 'valida_para_emitir': false},
      }),
    );

    final calc = await repo.calculate(draft);

    expect(calc.validForEmission, isFalse);
  });
}
