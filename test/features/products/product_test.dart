import 'package:billify/features/products/domain/product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee un servicio tal como lo devuelve el API', () {
    final product = Product.fromJson({
      'id': 'p1',
      'nombre': 'Instalación',
      'precio': '1500.50',
      'tasa_itbis': 0,
      'bien_servicio': 2,
    });

    expect(product.price, 1500.50);
    expect(product.itbisRate, 0);
    expect(product.type, ProductType.service);
    expect(product.active, isTrue);
  });

  test('no asume el ITBIS y lee activo como texto', () {
    final product = Product.fromJson({
      'id': 'p2',
      'nombre': 'Mouse',
      'activo': '0',
    });

    expect(product.itbisRate, isNull);
    expect(product.active, isFalse);
  });

  test('envía el tipo como bien_servicio y omite el código vacío', () {
    const input = ProductInput(
      name: 'Mouse',
      price: 850,
      type: ProductType.service,
    );
    final json = input.toJson();

    expect(json['bien_servicio'], 2);
    expect(json.containsKey('codigo'), isFalse);
  });
}
