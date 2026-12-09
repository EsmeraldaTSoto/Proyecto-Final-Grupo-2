// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'dart:typed_data';

import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Una página de GET /facturas.
class InvoicesPage {
  const InvoicesPage({required this.invoices, required this.total});

  final List<Invoice> invoices;
  final int total;
}

/// Llamadas al API del módulo Mis facturas. Los errores salen como
/// DioException y las pantallas los traducen con ApiException.from.
class InvoicesRepository {
  const InvoicesRepository(this._dio);

  static const int pageSize = 20;

  /// Máximo que acepta el API por página (se usa para el mapa).
  static const int maxPageSize = 100;

  /// Tope de páginas que carga el mapa, para no gastar el límite de 120/min.
  static const int maxMapPages = 5;

  final Dio _dio;

  /// [type] filtra por tipo de e-CF ('31', '32', ...). Null trae todas.
  Future<InvoicesPage> list({
    int page = 1,
    int perPage = pageSize,
    String? type,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.invoices,
      queryParameters: {
        'pagina': page,
        'por_pagina': perPage,
        'tipo_ecf': ?type,
      },
    );
    final data = response.data!;

    return InvoicesPage(
      invoices: [
        for (final item in data['facturas'] as List)
          Invoice.fromJson(item as Map<String, dynamic>),
      ],
      total: int.tryParse('${data['total']}') ?? 0,
    );
  }

  /// Todas las facturas que tienen ubicación, para el mapa.
  /// Carga hasta [maxMapPages] páginas de [maxPageSize].
  Future<List<Invoice>> listWithLocation() async {
    final invoices = <Invoice>[];
    for (var page = 1; page <= maxMapPages; page++) {
      final result = await list(page: page, perPage: maxPageSize);
      invoices.addAll(result.invoices);
      if (result.invoices.isEmpty || invoices.length >= result.total) break;
    }
    return [
      for (final invoice in invoices)
        if (invoice.hasLocation) invoice,
    ];
  }

  /// Detalle con ítems. Si estaba `enviado`, el API actualiza el estado.
  Future<Invoice> detail(String id) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '${ApiEndpoints.invoices}/$id',
    );
    return Invoice.fromJson(response.data!['factura'] as Map<String, dynamic>);
  }

  /// Crea un link público del PDF que se abre sin token durante [hours]
  /// horas (1 a 168). Sirve para abrir el PDF y para compartirlo.
  Future<InvoiceShareLink> createShareLink(String id, {int hours = 24}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '${ApiEndpoints.invoices}/$id/compartir',
      data: {'horas': hours.clamp(1, 168)},
    );
    return InvoiceShareLink.fromJson(response.data!);
  }

  /// PDF de la factura (GET /facturas/{id}/pdf, con token).
  Future<Uint8List> pdf(String id) async {
    final response = await _dio.get<List<int>>(
      '${ApiEndpoints.invoices}/$id/pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const []);
  }

  /// Emite una nota de débito (e-CF 33) y devuelve el id de la nota.
  Future<String> issueDebitNote(String id, Map<String, dynamic> body) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '${ApiEndpoints.invoices}/$id/nota-debito',
      data: body,
    );
    final note = response.data?['nota'];
    return note is Map ? '${note['id'] ?? ''}' : '';
  }

  /// Sube la firma dibujada (PNG) como adjunto de la factura.
  Future<void> uploadSignature(String id, Uint8List png) async {
    await _dio.post<Map<String, dynamic>>(
      '${ApiEndpoints.invoices}/$id/adjuntos',
      data: FormData.fromMap({
        'archivo': MultipartFile.fromBytes(
          png,
          filename: 'firma.png',
          contentType: DioMediaType('image', 'png'),
        ),
        'categoria': 'firma',
        'descripcion': 'Firma del cliente al recibir',
      }),
    );
  }
}

final invoicesRepositoryProvider = Provider<InvoicesRepository>(
      (ref) => InvoicesRepository(ref.watch(dioProvider)),
);