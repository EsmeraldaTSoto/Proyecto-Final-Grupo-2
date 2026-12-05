// Esmeralda Soto 2024-1861

/// Datos de "Mi empresa": lo que el API imprime en el encabezado de las
/// facturas y las proformas (`GET /empresa`).
///
/// Si el usuario no configuró nada ([configured] en `false`), el API devuelve
/// su nombre y su correo, y usa el logo por defecto.
class Company {
  const Company({
    required this.configured,
    required this.name,
    this.tradeName = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.printedRnc = '',
    this.logoUrl,
    this.usesDefaultLogo = true,
    this.defaultLogoUrl = '',
  });

  /// Convierte el objeto `empresa` que devuelve el API.
  factory Company.fromJson(Map<String, dynamic> json) => Company(
    configured: json['configurada'] == true,
    name: _text(json['nombre']),
    tradeName: _text(json['nombre_comercial']),
    address: _text(json['direccion']),
    phone: _text(json['telefono']),
    email: _text(json['correo']),
    website: _text(json['sitio_web']),
    printedRnc: _text(json['rnc_impreso']),
    logoUrl: _nullableText(json['logo_url']),
    // Si el API no lo manda, se asume que hay logo por defecto solo cuando
    // no hay logo propio.
    usesDefaultLogo:
        json['usa_logo_por_defecto'] as bool? ??
        _nullableText(json['logo_url']) == null,
    defaultLogoUrl: _text(json['logo_por_defecto_url']),
  );

  /// `false` mientras el usuario no ha guardado los datos de su empresa.
  final bool configured;

  /// Razón social.
  final String name;
  final String tradeName;
  final String address;
  final String phone;
  final String email;
  final String website;

  /// RNC que se imprime. Es el de la empresa de pruebas del curso y no se
  /// puede editar desde la app.
  final String printedRnc;

  /// URL pública del logo propio, o `null` si no ha subido uno.
  final String? logoUrl;
  final bool usesDefaultLogo;
  final String defaultLogoUrl;

  /// `true` si el usuario subió su propio logo.
  bool get hasOwnLogo => logoUrl != null;
}

/// Texto o cadena vacía si el valor no es un texto.
String _text(Object? value) => value is String ? value : '';

/// Texto o `null` si el valor no es un texto o está vacío.
String? _nullableText(Object? value) =>
    value is String && value.isNotEmpty ? value : null;
