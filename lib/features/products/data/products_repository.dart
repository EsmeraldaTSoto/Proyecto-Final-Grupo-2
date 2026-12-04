import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:billify/features/products/domain/unit_of_measure.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Una página de GET /productos.
class ProductsPage {
  const ProductsPage({required this.products, required this.total});

  final List<Product> products;
  final int total;
}

/// Llamadas al API del módulo de productos. Los errores salen como
/// DioException y las pantallas los traducen con ApiException.from.
class ProductsRepository {
  const ProductsRepository(this._dio);

  static const int pageSize = 20;

  final Dio _dio;

  /// Con [type] se piden solo productos o solo servicios. La emisión puede
  /// pasar [active] en true para ofrecer únicamente los activos.
  Future<ProductsPage> list({
    String query = '',
    ProductType? type,
    bool? active,
    int page = 1,
  }) async {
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
    final data = response.data!;

    return ProductsPage(
      products: [
        for (final item in data['productos'] as List)
          Product.fromJson(item as Map<String, dynamic>),
      ],
      total: int.tryParse('${data['total']}') ?? 0,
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
    final response = await _dio.get<Map<String, dynamic>>(
      '${ApiEndpoints.catalogs}/unidades_medida',
    );

    return [
      for (final item in response.data!['items'] as List)
        UnitOfMeasure.fromJson(item as Map<String, dynamic>),
    ];
  }
}

final productsRepositoryProvider = Provider<ProductsRepository>(
  (ref) => ProductsRepository(ref.watch(dioProvider)),
);
