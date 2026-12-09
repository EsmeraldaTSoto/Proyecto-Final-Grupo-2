import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:billify/features/invoices/presentation/signature_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Invoice.fromJson toma solo los adjuntos de categoria firma', () {
    final invoice = Invoice.fromJson({
      'id': 'f1',
      'adjuntos': [
        {'categoria': 'firma', 'url': 'https://x/archivos/a'},
        {'categoria': 'recibo', 'url': 'https://x/archivos/b'},
      ],
    });

    expect(invoice.signatureUrls, ['https://x/archivos/a']);
  });

  test('uploadSignature envia multipart con categoria firma', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
    late RequestOptions sent;
    dio.httpClientAdapter = _FakeAdapter((options) {
      sent = options;
      return ResponseBody.fromString(
        jsonEncode({'ok': true}),
        201,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    await InvoicesRepository(dio)
        .uploadSignature('f1', Uint8List.fromList([1, 2, 3]));

    expect(sent.path, '/facturas/f1/adjuntos');
    final form = sent.data as FormData;
    expect(Map.fromEntries(form.fields)['categoria'], 'firma');
    expect(form.files.single.key, 'archivo');
    expect(form.files.single.value.filename, 'firma.png');
  });

  test('signatureToPng genera un PNG', () async {
    final png = await signatureToPng([
      [const Offset(1, 1), const Offset(50, 20)],
    ], const Size(100, 40));

    expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });

  test('pdf descarga los bytes con GET /facturas/{id}/pdf', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
    dio.httpClientAdapter = _FakeAdapter((options) {
      expect(options.path, '/facturas/f1/pdf');
      return ResponseBody.fromBytes(
        [37, 80, 68, 70],
        200,
        headers: {
          Headers.contentTypeHeader: ['application/pdf'],
        },
      );
    });

    expect(await InvoicesRepository(dio).pdf('f1'), [37, 80, 68, 70]);
  });
}
