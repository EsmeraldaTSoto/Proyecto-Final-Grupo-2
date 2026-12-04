/// Valor del campo bien_servicio del API.
enum ProductType {
  product(1),
  service(2);

  const ProductType(this.code);

  final int code;
}

/// Producto o servicio tal como lo devuelve el API en GET /productos.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    this.code,
    this.description = '',
    this.category = '',
    this.itbisRate,
    this.priceWithItbis,
    this.unitCode = 47,
    this.unitName = '',
    this.type = ProductType.product,
    this.imageUrl,
    this.active = true,
    this.createdAt,
    this.updatedAt,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final isService =
        '${json['bien_servicio']}' == '2' || json['tipo'] == 'servicio';

    return Product(
      id: json['id'].toString(),
      name: json['nombre']?.toString() ?? '',
      price: double.tryParse('${json['precio']}') ?? 0,
      code: json['codigo']?.toString(),
      description: json['descripcion']?.toString() ?? '',
      category: json['categoria']?.toString() ?? '',
      itbisRate: double.tryParse('${json['tasa_itbis']}')?.toInt(),
      priceWithItbis: double.tryParse('${json['precio_con_itbis']}'),
      unitCode: int.tryParse('${json['unidad_medida']}') ?? 47,
      unitName: json['unidad_nombre']?.toString() ?? '',
      type: isService ? ProductType.service : ProductType.product,
      imageUrl: json['imagen_url']?.toString(),
      // Puede llegar como booleano, número o texto.
      active: !const {'false', '0'}.contains('${json['activo']}'),
      createdAt: DateTime.tryParse('${json['creado']}'),
      updatedAt: DateTime.tryParse('${json['actualizado']}'),
    );
  }

  final String id;
  final String name;

  /// Precio unitario sin ITBIS.
  final double price;
  final String? code;
  final String description;
  final String category;

  /// 18, 16 o 0. Es null si el API no la envía: no se asume ninguna tasa.
  final int? itbisRate;
  final double? priceWithItbis;

  /// Código DGII de la unidad de medida (47 es "Unidad").
  final int unitCode;
  final String unitName;
  final ProductType type;
  final String? imageUrl;
  final bool active;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// Datos que se envían en POST /productos y PUT /productos/{id}.
/// Los campos en null no se envían.
class ProductInput {
  const ProductInput({
    required this.name,
    required this.price,
    this.code,
    this.description,
    this.category,
    this.itbisRate = 18,
    this.unitCode = 47,
    this.type = ProductType.product,
    this.imageUrl,
    this.active = true,
  });

  /// El API admite 80 caracteres como máximo porque sale en la factura.
  static const int maxNameLength = 80;

  final String name;
  final double price;

  /// Debe ser único por usuario. Al crear, un campo vacío se pasa como null;
  /// al editar se envía '' para borrar el código que ya tenía.
  final String? code;
  final String? description;
  final String? category;
  final int itbisRate;
  final int unitCode;
  final ProductType type;
  final String? imageUrl;
  final bool active;

  Map<String, dynamic> toJson() {
    return {
      'nombre': name.trim(),
      'precio': price,
      if (code != null) 'codigo': code,
      if (description != null) 'descripcion': description,
      if (category != null) 'categoria': category,
      'tasa_itbis': itbisRate,
      'unidad_medida': unitCode,
      'bien_servicio': type.code,
      if (imageUrl != null) 'imagen_url': imageUrl,
      'activo': active,
    };
  }
}
