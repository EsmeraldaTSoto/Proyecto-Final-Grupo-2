import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/core/storage/cached_fetch.dart';
import 'package:billify/core/storage/json_cache.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:billify/features/products/domain/unit_of_measure.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Una página de GET /productos.
class ProductsPage {
  const ProductsPage({
    required this.products,
    required this.total,
    this.fromCache = false,
  });

  final List<Product> products;
  final int total;

  final bool fromCache;
}

/// Los errores salen como DioException y las pantallas los traducen con
/// ApiException.from.
class ProductsRepository {
  const ProductsRepository(this._dio, [this._cache]);

  static const int pageSize = 20;

  final Dio _dio;
  final JsonCache? _cache;

  /// [active] en true deja solo los activos (lo usa la emisión). Sin internet
  /// devuelve la última página guardada con los mismos filtros.
  Future<ProductsPage> list({
    String query = '',
    ProductType? type,
    bool? active,
    int page = 1,
  }) async {
    final result = await fetchJsonCached(
      cache: _cache,
      key:
          'products?q=$query&tipo=${type?.name ?? ''}'
          '&activo=${active ?? ''}&pagina=$page',
      fetch: () async {
        final response = await _dio.get<Map<String, dynamic>>(
          ApiEndpoints.products,
          queryParameters: {
            if (query.isNotEmpty) 'q': query,
            if (type != null)
              'tipo': type == ProductType.service ? 'servicio' : 'producto',
            'activo': ?active,
            'pagina': page,
            'por_pagina': pageSize,
          },
        );
        return response.data!;
      },
    );
    final data = result.data;

    return ProductsPage(
      products: [
        for (final item in data['productos'] as List)
          Product.fromJson(item as Map<String, dynamic>),
      ],
      total: int.tryParse('${data['total']}') ?? 0,
      fromCache: result.fromCache,
    );
  }

  Future<void> create(ProductInput input) async {
    await _dio.post<dynamic>(ApiEndpoints.products, data: input.toJson());
  }

  /// El API modifica solo los campos enviados.
  Future<void> update(String id, ProductInput input) async {
    await _dio.put<dynamic>(
      '${ApiEndpoints.products}/$id',
      data: input.toJson(),
    );
  }

  Future<void> delete(String id) async {
    await _dio.delete<dynamic>('${ApiEndpoints.products}/$id');
  }

  Future<List<UnitOfMeasure>> units() async {
    final result = await fetchJsonCached(
      cache: _cache,
      key: 'catalogs/unidades_medida',
      fetch: () async {
        final response = await _dio.get<Map<String, dynamic>>(
          '${ApiEndpoints.catalogs}/unidades_medida',
        );
        return response.data!;
      },
    );

    return [
      for (final item in result.data['items'] as List)
        UnitOfMeasure.fromJson(item as Map<String, dynamic>),
    ];
  }
}

final productsRepositoryProvider = Provider<ProductsRepository>(
  (ref) =>
      ProductsRepository(ref.watch(dioProvider), ref.watch(jsonCacheProvider)),
);
