// Esmeralda Soto 2024-1861

String? _nonEmpty(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

/// Usuario de la sesión (respuesta de `/auth/login`, `/auth/me`, `/usuarios`).
class AppUser {
  const AppUser({
    required this.id,
    required this.correo,
    required this.nombre,
    required this.apellido,
    required this.matricula,
    this.fotoUrl,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: '${json['id'] ?? ''}',
    correo: '${json['correo'] ?? ''}',
    nombre: '${json['nombre'] ?? ''}',
    apellido: '${json['apellido'] ?? ''}',
    matricula: '${json['matricula'] ?? ''}',
    fotoUrl: _nonEmpty(json['foto_url']),
  );

  final String id;
  final String correo;
  final String nombre;
  final String apellido;
  final String matricula;
  final String? fotoUrl;

  String get nombreCompleto => '$nombre $apellido'.trim();
}

/// Respuesta de `POST /auth/login`.
class LoginResult {
  const LoginResult({
    required this.token,
    required this.debeCambiarClave,
    this.expira,
    this.usuario,
  });

  final String token;
  final bool debeCambiarClave;
  final DateTime? expira;
  final AppUser? usuario;
}