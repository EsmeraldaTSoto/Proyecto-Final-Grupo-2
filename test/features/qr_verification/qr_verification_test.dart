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

  group('QrVerificationRepository.verify', () {
    test('verifica factura cuando e-NCF, MontoTotal y CodigoSeguridad coinciden', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        expect(options.path, '/facturas');
        return _jsonResponse({
          'facturas': [
            {
              'id': 10,
              'encf': 'E310000000099',
              'estado_dgii': 'Aceptada',
              'total': 2360.0,
              'codigo_seguridad': 'XYZ789',
            },
          ],
        });
      });

      final repo = QrVerificationRepository(dio);
      final result = await repo.verify(
        'https://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?eNCF=E310000000099&MontoTotal=2360.00&CodigoSeguridad=XYZ789',
      );

      expect(result.foundInSystem, isTrue);
      expect(result.hasDataMismatch, isFalse);
      expect(result.isValid, isTrue);
      expect(result.officialExternalUrl, isNotNull);
    });

    test('marca hasDataMismatch e invalida cuando MontoTotal no coincide', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({
          'facturas': [
            {
              'id': 10,
              'encf': 'E310000000099',
              'estado_dgii': 'Aceptada',
              'total': 2360.0,
              'codigo_seguridad': 'XYZ789',
            },
          ],
        });
      });

      final repo = QrVerificationRepository(dio);
      final result = await repo.verify(
        'https://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?eNCF=E310000000099&MontoTotal=9999.00&CodigoSeguridad=XYZ789',
      );

      expect(result.foundInSystem, isTrue);
      expect(result.hasDataMismatch, isTrue);
      expect(result.isValid, isFalse);
    });

    test('marca hasDataMismatch e invalida cuando CodigoSeguridad no coincide', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({
          'facturas': [
            {
              'id': 10,
              'encf': 'E310000000099',
              'estado_dgii': 'Aceptada',
              'total': 2360.0,
              'codigo_seguridad': 'XYZ789',
            },
          ],
        });
      });

      final repo = QrVerificationRepository(dio);
      final result = await repo.verify(
        'https://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?eNCF=E310000000099&MontoTotal=2360.00&CodigoSeguridad=OTRO00',
      );

      expect(result.foundInSystem, isTrue);
      expect(result.hasDataMismatch, isTrue);
      expect(result.isValid, isFalse);
    });

    test('oculta officialExternalUrl cuando el enlace no es HTTPS oficial', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({'facturas': []});
      });

      final repo = QrVerificationRepository(dio);
      final result = await repo.verify(
        'https://sitio-falso.com/verificar?eNCF=E310000000099',
      );

      expect(result.payload.isDgiiUrl, isFalse);
      expect(result.officialExternalUrl, isNull);
    });

    test('codifica el ID con Uri.encodeComponent al consultar detalle', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        expect(options.path, '/facturas/48');
        return _jsonResponse({
          'factura': {
            'id': 48,
            'encf': 'E310000000048',
            'estado_dgii': 'Aceptada',
            'total': 1000.0,
          },
        });
      });

      final repo = QrVerificationRepository(dio);
      final result = await repo.verify('48');

      expect(result.isValid, isTrue);
      expect(result.invoice?.id, '48');
    });

    test(
      'retorna null cuando el API devuelve facturas que no coinciden exactamente',
      () async {
        final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
        dio.httpClientAdapter = _FakeAdapter((_) async {
          return _jsonResponse({
            'facturas': [
              {
                'id': 1,
                'encf': 'E310000000001',
                'estado_dgii': 'Aceptada',
                'total': 500.0,
              },
            ],
          });
        });

        final repo = QrVerificationRepository(dio);
        final result = await repo.verify('E310000000999');

        expect(result.foundInSystem, isFalse);
        expect(result.isValid, isFalse);
        expect(result.invoice, isNull);
      },
    );

    test('un enlace DGII no encontrado en el sistema no se marca como valido', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({'facturas': []});
      });

      final repo = QrVerificationRepository(dio);
      final result = await repo.verify(
        'https://ecf.dgii.gov.do/TesteCF/ConsultaTimbre?eNCF=E310000000777',
      );

      expect(result.payload.isDgiiUrl, isTrue);
      expect(result.officialExternalUrl, isNotNull);
      expect(result.foundInSystem, isFalse);
      expect(result.isValid, isFalse);
    });

    test('maneja HTTP 404 sin lanzar excepcion', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({'mensaje': 'No encontrada'}, 404);
      });

      final repo = QrVerificationRepository(dio);
      final result = await repo.verify('9999');

      expect(result.foundInSystem, isFalse);
      expect(result.invoice, isNull);
    });

    test('propaga errores de red o servidor para ser manejados por la UI', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://factura.ia3x.com/apix'));
      dio.httpClientAdapter = _FakeAdapter((_) async {
        return _jsonResponse({'mensaje': 'Error interno'}, 500);
      });

      final repo = QrVerificationRepository(dio);
      expect(() => repo.verify('E310000000001'), throwsA(isA<DioException>()));
    });
  });
}
