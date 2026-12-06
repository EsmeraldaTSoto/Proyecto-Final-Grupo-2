import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/core/storage/cached_fetch.dart';
import 'package:billify/core/storage/json_cache.dart';
import 'package:billify/features/clients/domain/client.dart';
import 'package:billify/features/clients/domain/rnc_info.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Una página de GET /clientes.
class ClientsPage {
  const ClientsPage({
    required this.clients,
    required this.total,
    this.fromCache = false,
  });

  final List<Client> clients;
  final int total;

  final bool fromCache;
}

/// Los errores salen como DioException y las pantallas los traducen con
/// ApiException.from.
class ClientsRepository {
  const ClientsRepository(this._dio, [this._cache]);

  static const int pageSize = 20;

  final Dio _dio;
  final JsonCache? _cache;

  /// Sin internet devuelve la última página guardada con esta misma búsqueda.
  Future<ClientsPage> list({String query = '', int page = 1}) async {
    final result = await fetchJsonCached(
      cache: _cache,
      key: 'clients?q=$query&pagina=$page',
      fetch: () async {
        final response = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.clients,
          queryParameters: {
            if (query.isNotEmpty) 'q': query,
            'pagina': page,
            'por_pagina': pageSize,
          },
        );
        return response.data!;
      },
    );
    final data = result.data;

    return ClientsPage(
      clients: [
        for (final item in data['clientes'] as List)
          Client.fromJson(item as Map<String, dynamic>),
      ],
      total: int.tryParse('${data['total']}') ?? 0,
      fromCache: result.fromCache,
    );
  }

  Future<void> create(ClientInput input) async {
    await _dio.post<dynamic>(ApiEndpoints.clients, data: input.toJson());
  }

  Future<void> update(String id, ClientInput input) async {
    await _dio.put<dynamic>(
      '${ApiEndpoints.clients}/$id',
      data: input.toJson(),
    );
  }

  Future<void> delete(String id) async {
    await _dio.delete<dynamic>('${ApiEndpoints.clients}/$id');
  }

  /// El API limita esta consulta a 20 por minuto.
  Future<RncInfo> lookupRnc(String rnc) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '${ApiEndpoints.rncLookup}/${Client.normalizeRnc(rnc)}',
    );
    return RncInfo.fromJson(
      response.data!['contribuyente'] as Map<String, dynamic>,
    );
  }
}

final clientsRepositoryProvider = Provider<ClientsRepository>(
  (ref) =>
      ClientsRepository(ref.watch(dioProvider), ref.watch(jsonCacheProvider)),
);
