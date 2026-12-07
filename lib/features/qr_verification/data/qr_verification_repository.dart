// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/qr_verification/domain/qr_verification_result.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Valida el contenido de un QR de factura contra el API del sistema.
class QrVerificationRepository {
  const QrVerificationRepository(this._dio);

  final Dio _dio;

  Future<QrVerificationResult> verify(String rawCode) async {
    final payload = QrPayloadInfo.parse(rawCode);
    VerifiedInvoice? invoice;

    // 1. Si el QR trae ID numérico de factura, consulta el detalle directo.
    final id = payload.invoiceId;
    if (id != null && id.isNotEmpty) {
      invoice = await _fetchById(id);
    }

    // 2. Si no se encontró por ID, busca por e-NCF o término en el listado.
    if (invoice == null && payload.lookupTerm.isNotEmpty) {
      invoice = await _searchInvoice(payload.lookupTerm);
    }

    return QrVerificationResult(payload: payload, invoice: invoice);
  }

  Future<VerifiedInvoice?> _fetchById(String id) async {
    try {
      final response = await _dio.get<dynamic>(
        '${ApiEndpoints.invoices}/$id',
      );
      final raw = response.data;
      if (raw is Map<String, dynamic>) {
        final map = raw['factura'] is Map<String, dynamic>
            ? raw['factura'] as Map<String, dynamic>
            : raw;
        return VerifiedInvoice.fromJson(map);
      }
      return null;
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<VerifiedInvoice?> _searchInvoice(String term) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.invoices,
        queryParameters: {'q': term, 'pagina': 1, 'por_pagina': 10},
      );
      final raw = response.data;
      final List items;

      if (raw is Map<String, dynamic>) {
        items =
            (raw['facturas'] ?? raw['items'] ?? raw['data'] ?? const [])
                as List;
      } else if (raw is List) {
        items = raw;
      } else {
        return null;
      }

      final normalized = term.toUpperCase();
      for (final item in items) {
        if (item is! Map<String, dynamic>) continue;
        final candidate = VerifiedInvoice.fromJson(item);
        if (candidate.encf.toUpperCase() == normalized ||
            candidate.id == term) {
          return candidate;
        }
      }
      if (items.isNotEmpty && items.first is Map<String, dynamic>) {
        return VerifiedInvoice.fromJson(items.first as Map<String, dynamic>);
      }
      return null;
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }
}

final qrVerificationRepositoryProvider = Provider<QrVerificationRepository>(
  (ref) => QrVerificationRepository(ref.watch(dioProvider)),
);