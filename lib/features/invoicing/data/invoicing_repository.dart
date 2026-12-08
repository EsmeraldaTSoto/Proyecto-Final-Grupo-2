import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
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

  Future<InvoiceEmissionResult> checkInvoiceStatus(String invoiceId) async {
    final response = await _dio.get('${ApiEndpoints.invoices}/$invoiceId');

    final body = response.data ?? <String, dynamic>{};
    final data = body['factura'] is Map<String, dynamic>
        ? body['factura'] as Map<String, dynamic>
        : (body['data'] is Map<String, dynamic>
              ? body['data'] as Map<String, dynamic>
              : body);

    return InvoiceEmissionResult.fromJson(data);
  }

  Map<String, dynamic> _buildPayload(InvoiceDraft draft) {
    return {
      'tipo_ecf': draft.type.code,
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
            'tasa_itbis': item.product.itbisRate,
          },
      ],
    };
  }
}

final invoicingRepositoryProvider = Provider<InvoicingRepository>(
  (ref) => InvoicingRepository(ref.watch(dioProvider)),
);
