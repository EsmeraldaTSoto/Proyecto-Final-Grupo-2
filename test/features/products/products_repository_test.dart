import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/features/products/data/products_repository.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

void main() {
  ProductsRepository build(FakeAdapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    return ProductsRepository(dio);
  }

  test('lista con búsqueda y filtro de servicios', () async {
    final adapter = FakeAdapter(
      (_) => jsonResponse({
        'ok': true,
        'total': 1,
        'productos': [
          {
            'id': 'p1',
            'nombre': 'Instalación',
            'precio': 500,
            'bien_servicio': 2,
          },
        ],
      }, 200),
    );

    final page = await build(adapter)
        .list(query: 'ins', type: ProductType.service);

    expect(page.total, 1);
    expect(page.products.single.type, ProductType.service);
    expect(adapter.lastRequest?.path, ApiEndpoints.products);
    expect(adapter.lastRequest?.queryParameters, {
      'q': 'ins',
      'tipo': 'servicio',
      'pagina': 1,
      'por_pagina': ProductsRepository.pageSize,
    });
  });

  test('lee el catálogo de unidades de medida', () async {
    final adapter = FakeAdapter(
      (_) => jsonResponse({
        'ok': true,
        'items': [
          {'codigo': 47, 'nombre': 'Unidad'},
        ],
      }, 200),
    );

    final units = await build(adapter).units();

    expect(units.single.code, 47);
    expect(units.single.name, 'Unidad');
  });
}
