// Elian M. Ramirez Luciano 2019-7587
import 'dart:convert';
import 'dart:typed_data';

import 'package:billify/features/qr_verification/data/qr_verification_repository.dart';
import 'package:billify/features/qr_verification/domain/qr_verification_result.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object data, [int statusCode = 200]) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('QrPayloadInfo.parse', () {
    test('extrae parametros de URL oficial HTTPS de la DGII', () {
      const url =
          'https://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?RncEmisor=131000001&eNCF=E310000000001&MontoTotal=1500.50&CodigoSeguridad=ABC123&FechaEmision=07-12-2026';
      final info = QrPayloadInfo.parse(url);

      expect(info.isDgiiUrl, isTrue);
      expect(info.issuerRnc, '131000001');
      expect(info.encf, 'E310000000001');
      expect(info.totalAmount, 1500.50);
      expect(info.securityCode, 'ABC123');
      expect(info.issueDate, '07-12-2026');
    });

    test('rechaza URLs sin HTTPS o de dominios no oficiales', () {
      final httpDgii = QrPayloadInfo.parse(
        'http://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?eNCF=E310000000001',
      );
      expect(httpDgii.isDgiiUrl, isFalse);

      final fakeDomain = QrPayloadInfo.parse(
        'https://sitio-falso.com/dgii.gov.do',
      );
      expect(fakeDomain.isDgiiUrl, isFalse);
    });

    test('reconoce e-NCF directo e ID numerico', () {
      final encfInfo = QrPayloadInfo.parse('e320000000015');
      expect(encfInfo.encf, 'E320000000015');
      expect(encfInfo.invoiceId, isNull);

      final idInfo = QrPayloadInfo.parse('48');
      expect(idInfo.invoiceId, '48');
      expect(idInfo.encf, isNull);
    });
  });

  group('QrVerificationRepository.verify (GET /facturas/verificar)', () {
    Dio dioWith(Future<ResponseBody> Function(RequestOptions) handler) {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter(handler);
      return dio;
    }

    test('envia el QR completo y marca valida cuando el API lo confirma', () async {
      const url =
          'https://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?eNCF=E310000000099&MontoTotal=2360.00&CodigoSeguridad=XYZ789';
      final repo = QrVerificationRepository(
        dioWith((options) async {
          expect(options.path, '/facturas/verificar');
          expect(options.queryParameters['qr'], url);
          return _jsonResponse({
            'ok': true,
            'encontrada': true,
            'valida': true,
            'mensaje': 'Factura valida',
            'consulta_dgii_url': url,
            'factura': {'id': '10', 'ncf': 'E310000000099', 'total': 2360.0},
          });
        }),
      );

      final result = await repo.verify(url);

      expect(result.foundInSystem, isTrue);
      expect(result.isValid, isTrue);
      expect(result.hasDataMismatch, isFalse);
      expect(result.message, 'Factura valida');
      expect(result.invoice!.encf, 'E310000000099');
      expect(result.officialExternalUrl, url);
    });

    test(
      'marca discrepancia cuando el API la encuentra pero no es valida',
      () async {
        final repo = QrVerificationRepository(
          dioWith(
            (_) async => _jsonResponse({
              'ok': true,
              'encontrada': true,
              'valida': false,
              'mensaje': 'El monto no coincide',
              'factura': {'id': '10', 'ncf': 'E310000000099', 'total': 2360.0},
            }),
          ),
        );

        final result = await repo.verify(
          'https://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?eNCF=E310000000099&MontoTotal=9999.00',
        );

        expect(result.foundInSystem, isTrue);
        expect(result.hasDataMismatch, isTrue);
        expect(result.isValid, isFalse);
      },
    );

    test('envia ncf cuando el texto leido es un e-NCF', () async {
      final repo = QrVerificationRepository(
        dioWith((options) async {
          expect(options.queryParameters['ncf'], 'E310000000001');
          expect(options.queryParameters.containsKey('qr'), isFalse);
          return _jsonResponse({
            'ok': true,
            'encontrada': false,
            'valida': false,
          });
        }),
      );

      final result = await repo.verify('e310000000001');

      expect(result.foundInSystem, isFalse);
      expect(result.isValid, isFalse);
      expect(result.hasDataMismatch, isFalse);
    });

    test(
      '422 (QR que no es de la DGII) devuelve no valida con el mensaje del API',
      () async {
        final repo = QrVerificationRepository(
          dioWith(
            (_) async => _jsonResponse({
              'ok': false,
              'error': 'QR invalido',
              'codigo': 'QR_INVALIDO',
            }, 422),
          ),
        );

        final result = await repo.verify('https://sitio-falso.com/x');

        expect(result.foundInSystem, isFalse);
        expect(result.isValid, isFalse);
        expect(result.message, isNotEmpty);
      },
    );

    test('propaga errores del servidor distintos de 404 y 422', () async {
      final repo = QrVerificationRepository(
        dioWith(
          (_) async => _jsonResponse({'ok': false, 'error': 'Fallo'}, 500),
        ),
      );

      expect(() => repo.verify('E310000000001'), throwsA(isA<DioException>()));
    });
  });
}
