/// Cliente tal como lo devuelve el API en GET /clientes.
class Client {
  const Client({
    required this.id,
    required this.name,
    this.rnc,
    this.tradeName = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.provinceCode,
    this.municipalityCode,
    this.latitude,
    this.longitude,
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  factory Client.fromJson(Map<String, dynamic> json) {
    return Client(
      id: json['id'].toString(),
      name: json['nombre']?.toString() ?? '',
      rnc: json['rnc']?.toString(),
      tradeName: json['nombre_comercial']?.toString() ?? '',
      phone: json['telefono']?.toString() ?? '',
      email: json['correo']?.toString() ?? '',
      address: json['direccion']?.toString() ?? '',
      provinceCode: json['provincia']?.toString(),
      municipalityCode: json['municipio']?.toString(),
      latitude: double.tryParse('${json['latitud']}'),
      longitude: double.tryParse('${json['longitud']}'),
      notes: json['notas']?.toString() ?? '',
      createdAt: DateTime.tryParse('${json['creado']}'),
      updatedAt: DateTime.tryParse('${json['actualizado']}'),
    );
  }

  final String id;
  final String name;
  final String? rnc;
  final String tradeName;
  final String phone;
  final String email;
  final String address;
  final String? provinceCode;
  final String? municipalityCode;
  final double? latitude;
  final double? longitude;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// La factura tipo 31 exige un receptor con RNC o cédula.
  bool get hasValidRnc => rnc != null && isValidRnc(rnc!);

  /// Quita los espacios y guiones que se suelen escribir en el formulario.
  static String normalizeRnc(String value) =>
      value.replaceAll(RegExp(r'[\s-]'), '');

  /// El API acepta 9 dígitos (RNC) u 11 (cédula).
  static bool isValidRnc(String value) =>
      RegExp(r'^(\d{9}|\d{11})$').hasMatch(normalizeRnc(value));
}

/// Datos que se envían en POST /clientes y PUT /clientes/{id}.
/// Los campos en null no se envían.
class ClientInput {
  const ClientInput({
    required this.name,
    this.rnc,
    this.tradeName,
    this.phone,
    this.email,
    this.address,
    this.provinceCode,
    this.municipalityCode,
    this.latitude,
    this.longitude,
    this.notes,
  });

  final String name;
  final String? rnc;
  final String? tradeName;
  final String? phone;
  final String? email;
  final String? address;
  final String? provinceCode;
  final String? municipalityCode;
  final double? latitude;
  final double? longitude;
  final String? notes;

  Map<String, dynamic> toJson() {
    return {
      'nombre': name.trim(),
      if (rnc != null) 'rnc': Client.normalizeRnc(rnc!),
      if (tradeName != null) 'nombre_comercial': tradeName,
      if (phone != null) 'telefono': phone,
      if (email != null) 'correo': email,
      if (address != null) 'direccion': address,
      if (provinceCode != null) 'provincia': provinceCode,
      if (municipalityCode != null) 'municipio': municipalityCode,
      if (latitude != null) 'latitud': latitude,
      if (longitude != null) 'longitud': longitude,
      if (notes != null) 'notas': notes,
    };
  }
}
