// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/qr_verification/domain/qr_verification_result.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Valida el contenido de un QR de factura con GET /facturas/verificar.
/// El API compara RNC emisor, monto, fecha y código de seguridad y responde
/// `valida`; funciona con facturas de cualquier usuario.
class QrVerificationRepository {
  const QrVerificationRepository(this._dio);

  final Dio _dio;

  Future<QrVerificationResult> verify(String rawCode) async {
    final payload = QrPayloadInfo.parse(rawCode);
    final query = payload.verificationUrl != null
        ? {'qr': payload.raw}
        : {'ncf': payload.lookupTerm};

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.verifyInvoice,
        queryParameters: query,
      );
      final body = response.data ?? const <String, dynamic>{};
      final invoice = body['factura'];
      final dgiiUrl = body['consulta_dgii_url'];
      return QrVerificationResult(
        payload: payload,
        invoice: body['encontrada'] == true && invoice is Map<String, dynamic>
            ? VerifiedInvoice.fromJson({
                ...invoice,
                'url_dgii': ?dgiiUrl,
              })
            : null,
        valid: body['valida'] == true,
        message: body['mensaje']?.toString(),
      );
    } on DioException catch (error) {
      // 422: QR inválido o que no es de la DGII; 404: no existe.
      final status = error.response?.statusCode;
      if (status == 404 || status == 422) {
        return QrVerificationResult(
          payload: payload,
          valid: false,
          message: ApiException.from(error).message,
        );
      }
      rethrow;
    }
  }
}

final qrVerificationRepositoryProvider = Provider<QrVerificationRepository>(
  (ref) => QrVerificationRepository(ref.watch(dioProvider)),
);
