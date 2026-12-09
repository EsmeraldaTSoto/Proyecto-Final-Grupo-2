import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/invoicing/domain/invoice_calculation.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoice_emission_result.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Llamadas al API del módulo de emisión. Los errores salen como
// DioException y el controlador los traduce con ApiException.from.
class InvoicingRepository {
  const InvoicingRepository(this._dio);

  final Dio _dio;

  Future<InvoiceEmissionResult> emitInvoice(InvoiceDraft draft) async {
    final response = await _dio.post(
      ApiEndpoints.emitInvoice,
      data: _buildPayload(draft),
    );

    final body = response.data ?? <String, dynamic>{};
    final data = body['factura'] is Map<String, dynamic>
        ? body['factura'] as Map<String, dynamic>
        : (body['data'] is Map<String, dynamic>
              ? body['data'] as Map<String, dynamic>
              : body);

    return InvoiceEmissionResult.fromJson(data);
  }

  // GET /facturas/{id}/estado consulta el TrackId en DGII y no devuelve el id.
  Future<InvoiceEmissionResult> checkInvoiceStatus(String invoiceId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '${ApiEndpoints.invoices}/${Uri.encodeComponent(invoiceId)}/estado',
    );

    final body = response.data ?? const <String, dynamic>{};
    return InvoiceEmissionResult.fromJson({
      ...body,
      'id': invoiceId,
      'mensaje': body['mensaje_dgii'] ?? body['mensaje'],
    });
  }

  // POST /facturas/calcular: totales y avisos del servidor, sin tocar la DGII.
  Future<InvoiceCalculation> calculate(InvoiceDraft draft) async {
    final payload = _buildPayload(draft)
      ..remove('latitud')
      ..remove('longitud')
      ..remove('notas')
      ..['tipo_ecf'] = draft.type.calculationCode;
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.calculateInvoice,
      data: payload,
    );
    final calc = response.data?['calculo'];
    return InvoiceCalculation.fromJson(
      calc is Map<String, dynamic> ? calc : const {},
    );
  }

  Map<String, dynamic> _buildPayload(InvoiceDraft draft) {
    return {
      'tipo_ecf': '${draft.type.code}',
      if (draft.client != null) 'cliente_id': draft.client!.id,
      if (draft.client?.rnc != null) 'rnc_receptor': draft.client!.rnc,
      if (draft.notes.trim().isNotEmpty) 'notas': draft.notes.trim(),
      if (draft.latitude != null) 'latitud': draft.latitude,
      if (draft.longitude != null) 'longitud': draft.longitude,
      'items': [
        for (final item in draft.items)
          {
            'producto_id': item.product.id,
            'cantidad': item.quantity,
            'precio_unitario': item.unitPrice,
            if (item.discount > 0) 'descuento': item.discount,
            'tasa_itbis': draft.type.isItbisExempt ? 0 : item.product.itbisRate,
          },
      ],
    };
  }
}

final invoicingRepositoryProvider = Provider<InvoicingRepository>(
  (ref) => InvoicingRepository(ref.watch(dioProvider)),
);
