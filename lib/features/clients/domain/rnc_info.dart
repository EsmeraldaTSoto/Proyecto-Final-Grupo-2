/// Datos del contribuyente que devuelve GET /rnc/{rnc}.
class RncInfo {
  const RncInfo({
    required this.name,
    this.tradeName = '',
    this.status = '',
  });

  factory RncInfo.fromJson(Map<String, dynamic> json) {
    return RncInfo(
      name: json['nombre']?.toString() ?? '',
      tradeName: json['nombre_comercial']?.toString() ?? '',
      status: json['estado']?.toString() ?? '',
    );
  }

  final String name;
  final String tradeName;
  final String status;
}
