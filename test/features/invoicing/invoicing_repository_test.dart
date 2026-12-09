import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/clients/domain/client.dart';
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

  test('tipo 44 envia ITBIS 0 y calcula como 31', () async {
    final repo = _repo((options) {
      final body = options.data as Map<String, dynamic>;
      expect(body['tipo_ecf'], '31');
      expect((body['items'] as List).single['tasa_itbis'], 0);
      return _json({
        'ok': true,
        'calculo': {'total': 190},
      });
    });

    await repo.calculate(draft.copyWith(type: InvoiceType.regimenEspecial));
  });

  test('tipo 44 suma ITBIS 0 y el 45 exige RNC que empiece con 4', () {
    const client = Client(id: 'c1', name: 'Empresa', rnc: '131880681');
    const state = Client(id: 'c2', name: 'Ministerio', rnc: '401000000');
    final exempt = draft.copyWith(
      type: InvoiceType.regimenEspecial,
      client: client,
    );

    expect(exempt.totalItbis, 0);
    expect(exempt.total, 190);
    expect(exempt.isReadyToEmit, isTrue);
    expect(
      draft
          .copyWith(type: InvoiceType.gubernamental, client: client)
          .isReadyToEmit,
      isFalse,
    );
    expect(
      draft
          .copyWith(type: InvoiceType.gubernamental, client: state)
          .isReadyToEmit,
      isTrue,
    );
    expect(
      draft.copyWith(type: InvoiceType.regimenEspecial).isReadyToEmit,
      isFalse,
    );
  });

  test(
    'emitInvoice envia el descuento restado del precio, sin descuento',
    () async {
      final repo = _repo((options) {
        expect(options.path, '/facturas');
        final item =
            ((options.data as Map<String, dynamic>)['items'] as List).single
                as Map<String, dynamic>;
        expect(item.containsKey('descuento'), isFalse);
        // (100 x 2 - 10) / 2 = 95: misma base imponible de 190.
        expect(item['precio_unitario'], 95);
        return _json({
          'ok': true,
          'factura': {'id': 'f1', 'estado_dgii': 'aceptado'},
        });
      });

      await repo.emitInvoice(draft);
    },
  );

  test('netUnitPrice usa 4 decimales para no perder centavos', () {
    const item = InvoiceDraftItem(product: product, quantity: 3, discount: 10);

    // (300 - 10) / 3 = 96.6667; x 3 = 290.0001 -> 290.00 al redondear.
    expect(netUnitPrice(item), 96.6667);
    expect((netUnitPrice(item) * 3).toStringAsFixed(2), '290.00');
  });
}
