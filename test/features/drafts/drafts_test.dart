import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/clients/domain/client.dart';
import 'package:billify/features/drafts/data/drafts_repository.dart';
import 'package:billify/features/drafts/domain/saved_draft.dart';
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

DraftsRepository _repo(ResponseBody Function(RequestOptions) handler) {
  final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
  dio.httpClientAdapter = _FakeAdapter(handler);
  return DraftsRepository(dio);
}

const _draft = InvoiceDraft(
  type: InvoiceType.creditoFiscal,
  client: Client(id: 'c1', name: 'EMPRESA SRL', rnc: '131880681'),
  items: [
    InvoiceDraftItem(
      product: Product(id: 'p1', name: 'Mouse', price: 850, itbisRate: 18),
      quantity: 2,
      discount: 50,
    ),
  ],
  notes: 'Entregar el lunes',
);

void main() {
  test('payload y fromJson conservan el borrador al ir y volver', () {
    final payload = SavedDraft.payload(_draft, 'Pedido tienda');

    expect(payload['tipo_ecf'], '31');
    expect(payload['cliente_id'], 'c1');
    expect(payload.containsKey('latitud'), isFalse);

    final restored = SavedDraft.fromJson({
      ...payload,
      'id': 'b1',
      'completo': true,
      'total': 1947,
    }).toInvoiceDraft();

    expect(restored.type, InvoiceType.creditoFiscal);
    expect(restored.client!.id, 'c1');
    expect(restored.client!.name, 'EMPRESA SRL');
    expect(restored.client!.rnc, '131880681');
    expect(restored.notes, 'Entregar el lunes');
    final item = restored.items.single;
    expect(item.product.id, 'p1');
    expect(item.product.name, 'Mouse');
    expect(item.product.itbisRate, 18);
    expect(item.unitPrice, 850);
    expect(item.quantity, 2);
    expect(item.discount, 50);
    expect(restored.isReadyToEmit, isTrue);
  });

  test('fromJson tolera un borrador vacio', () {
    final draft = SavedDraft.fromJson({'id': 'b2'});

    expect(draft.name, isEmpty);
    expect(draft.client, isNull);
    expect(draft.items, isEmpty);
    expect(draft.toInvoiceDraft().type, InvoiceType.consumo);
  });

  test('save crea con POST y actualiza con PUT', () async {
    final calls = <String>[];
    final repo = _repo((options) {
      calls.add('${options.method} ${options.path}');
      return _json({
        'ok': true,
        'borrador': {'id': 'b9'},
      });
    });

    expect(await repo.save(_draft, 'Uno'), 'b9');
    expect(await repo.save(_draft, 'Uno', id: 'b9'), 'b9');
    expect(calls, ['POST /borradores', 'PUT /borradores/b9']);
  });

  test('list lee los borradores', () async {
    final repo = _repo(
      (_) => _json({
        'ok': true,
        'borradores': [
          {
            'id': 'b1',
            'nombre': 'Pedido',
            'completo': false,
            'error_calculo': 'Falta el tipo de comprobante',
          },
        ],
      }),
    );

    final drafts = await repo.list();

    expect(drafts.single.name, 'Pedido');
    expect(drafts.single.complete, isFalse);
    expect(drafts.single.calculationError, 'Falta el tipo de comprobante');
  });

  test('proformaPdf descarga los bytes del PDF', () async {
    final repo = _repo((options) {
      expect(options.path, '/borradores/b1/pdf');
      return ResponseBody.fromBytes(
        [37, 80, 68, 70],
        200,
        headers: {
          Headers.contentTypeHeader: ['application/pdf'],
        },
      );
    });

    expect(await repo.proformaPdf('b1'), [37, 80, 68, 70]);
  });
}
