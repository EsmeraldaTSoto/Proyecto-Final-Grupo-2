// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

void main() {
  InvoicesRepository build(FakeAdapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    return InvoicesRepository(dio);
  }

  Map<String, dynamic> invoiceJson(String id, {bool withLocation = true}) => {
    'id': id,
    'tipo_ecf': '32',
    'ncf': 'E32000000000$id',
    'estado_dgii': 'aceptado',
    'total': 100,
    if (withLocation) 'ubicacion': {'latitud': 18.48, 'longitud': -69.93},
  };

  test('lee una página de facturas y manda el filtro por tipo', () async {
    final adapter = FakeAdapter(
          (_) => jsonResponse({
        'ok': true,
        'total': 45,
        'pagina': 2,
        'facturas': [invoiceJson('1')],
      }, 200),
    );

    final page = await build(adapter).list(page: 2, type: '31');

    expect(page.total, 45);
    expect(page.invoices.single.ncf, 'E320000000001');
    expect(adapter.lastRequest?.path, ApiEndpoints.invoices);
    expect(adapter.lastRequest?.queryParameters, {
      'pagina': 2,
      'por_pagina': InvoicesRepository.pageSize,
      'tipo_ecf': '31',
    });
  });

  test('sin filtro no manda tipo_ecf', () async {
    final adapter = FakeAdapter(
          (_) => jsonResponse({'ok': true, 'total': 0, 'facturas': []}, 200),
    );

    final page = await build(adapter).list();

    expect(page.invoices, isEmpty);
    expect(adapter.lastRequest?.queryParameters.containsKey('tipo_ecf'), false);
  });

  test('el detalle pide /facturas/{id}', () async {
    final adapter = FakeAdapter(
          (_) => jsonResponse({'ok': true, 'factura': invoiceJson('9')}, 200),
    );

    final invoice = await build(adapter).detail('9');

    expect(invoice.id, '9');
    expect(adapter.lastRequest?.path, '${ApiEndpoints.invoices}/9');
  });

  test('el link para compartir se pide con POST y las horas', () async {
    final adapter = FakeAdapter(
          (_) => jsonResponse({
        'ok': true,
        'url': 'https://example.test/archivos/abc',
        'expira': '2999-01-01T00:00:00Z',
        'horas': 24,
        'whatsapp_url': 'https://wa.me/?text=x',
      }, 201),
    );

    final link = await build(adapter).createShareLink('9');

    expect(link.url, 'https://example.test/archivos/abc');
    expect(adapter.lastRequest?.method, 'POST');
    expect(adapter.lastRequest?.path, '${ApiEndpoints.invoices}/9/compartir');
    expect(adapter.lastRequest?.data, {'horas': 24});
  });

  test('el mapa solo deja las facturas que tienen ubicación', () async {
    final adapter = FakeAdapter(
          (_) => jsonResponse({
        'ok': true,
        'total': 2,
        'facturas': [invoiceJson('1'), invoiceJson('2', withLocation: false)],
      }, 200),
    );

    final invoices = await build(adapter).listWithLocation();

    expect(invoices.map((invoice) => invoice.id), ['1']);
    expect(
      adapter.lastRequest?.queryParameters['por_pagina'],
      InvoicesRepository.maxPageSize,
    );
  });

  test('el mapa no pasa del tope de páginas aunque haya más facturas', () async {
    var requests = 0;
    final adapter = FakeAdapter((options) {
      requests++;
      final page = options.queryParameters['pagina'] as int;
      return jsonResponse({
        'ok': true,
        'total': 1000,
        'facturas': [
          for (var i = 0; i < InvoicesRepository.maxPageSize; i++)
            invoiceJson('$page-$i'),
        ],
      }, 200);
    });

    final invoices = await build(adapter).listWithLocation();

    expect(requests, InvoicesRepository.maxMapPages);
    expect(
      invoices,
      hasLength(InvoicesRepository.maxMapPages * InvoicesRepository.maxPageSize),
    );
    expect(
      adapter.lastRequest?.queryParameters['pagina'],
      InvoicesRepository.maxMapPages,
    );
  });
}