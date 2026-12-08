// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:billify/features/invoices/presentation/invoice_actions.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

void main() {
  InvoiceLinkCache build(FakeAdapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    return InvoiceLinkCache(InvoicesRepository(dio));
  }

  test('reutiliza el link mientras no vence', () async {
    var requests = 0;
    final cache = build(
      FakeAdapter((_) {
        requests++;
        return jsonResponse({
          'ok': true,
          'url': 'https://example.test/archivos/$requests',
          'expira': '2999-01-01T00:00:00Z',
        }, 201);
      }),
    );

    final first = await cache.linkFor('9');
    final second = await cache.linkFor('9');

    expect(requests, 1);
    expect(second.url, first.url);
  });

  test('pide un link nuevo para otra factura o si el anterior venció', () async {
    var requests = 0;
    final cache = build(
      FakeAdapter((options) {
        requests++;
        // La factura "vieja" devuelve un link ya vencido.
        final expired = options.path.contains('/vieja/');
        return jsonResponse({
          'ok': true,
          'url': 'https://example.test/archivos/$requests',
          'expira': expired ? '2000-01-01T00:00:00Z' : '2999-01-01T00:00:00Z',
        }, 201);
      }),
    );

    await cache.linkFor('9');
    await cache.linkFor('10');
    expect(requests, 2);

    await cache.linkFor('vieja');
    await cache.linkFor('vieja');
    expect(requests, 4);
  });
}