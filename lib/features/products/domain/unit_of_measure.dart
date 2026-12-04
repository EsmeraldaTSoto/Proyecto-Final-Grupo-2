/// Elemento del catálogo unidades_medida (GET /catalogos/unidades_medida).
class UnitOfMeasure {
  const UnitOfMeasure({required this.code, required this.name});

  factory UnitOfMeasure.fromJson(Map<String, dynamic> json) {
    return UnitOfMeasure(
      code: int.tryParse('${json['codigo']}') ?? 0,
      name: json['nombre']?.toString() ?? '',
    );
  }

  final int code;
  final String name;
}
