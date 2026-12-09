import 'dart:typed_data';

import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/drafts/domain/saved_draft.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Llamadas a /borradores. Los errores salen como DioException y las
/// pantallas los traducen con ApiException.from.
class DraftsRepository {
  const DraftsRepository(this._dio);

  final Dio _dio;

  // shortcut: solo la primera página (100), suficiente para la práctica.
  Future<List<SavedDraft>> list() async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.drafts,
      queryParameters: {'pagina': 1, 'por_pagina': 100},
    );
    final items = response.data?['borradores'];
    return items is List
        ? [
            for (final item in items)
              if (item is Map<String, dynamic>) SavedDraft.fromJson(item),
          ]
        : const [];
  }

  /// Crea el borrador, o lo actualiza si ya tiene [id]. Devuelve su id.
  Future<String> save(InvoiceDraft draft, String name, {String? id}) async {
    final data = SavedDraft.payload(draft, name);
    final response = id == null
        ? await _dio.post<Map<String, dynamic>>(ApiEndpoints.drafts, data: data)
        : await _dio.put<Map<String, dynamic>>(
            '${ApiEndpoints.drafts}/${Uri.encodeComponent(id)}',
            data: data,
          );
    final saved = response.data?['borrador'];
    return saved is Map<String, dynamic>
        ? '${saved['id'] ?? id ?? ''}'
        : id ?? '';
  }

  Future<void> delete(String id) =>
      _dio.delete<void>('${ApiEndpoints.drafts}/${Uri.encodeComponent(id)}');

  /// PDF de la proforma (GET /borradores/{id}/pdf). Necesita el token, por eso
  /// se descarga aquí y no se abre como enlace.
  Future<Uint8List> proformaPdf(String id) async {
    final response = await _dio.get<List<int>>(
      '${ApiEndpoints.drafts}/${Uri.encodeComponent(id)}/pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const []);
  }
}

final draftsRepositoryProvider = Provider<DraftsRepository>(
  (ref) => DraftsRepository(ref.watch(dioProvider)),
);
