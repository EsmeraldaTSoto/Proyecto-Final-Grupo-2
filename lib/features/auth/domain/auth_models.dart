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
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.studentId,
    this.photoUrl,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: '${json['id'] ?? ''}',
    email: '${json['correo'] ?? ''}',
    firstName: '${json['nombre'] ?? ''}',
    lastName: '${json['apellido'] ?? ''}',
    studentId: '${json['matricula'] ?? ''}',
    photoUrl: _nonEmpty(json['foto_url']),
  );

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String studentId;
  final String? photoUrl;

  String get fullName => '$firstName $lastName'.trim();
}

/// Respuesta de `POST /auth/login`.
class LoginResult {
  const LoginResult({
    required this.token,
    required this.mustChangePassword,
    this.expiresAt,
    this.user,
  });

  final String token;
  final bool mustChangePassword;
  final DateTime? expiresAt;
  final AppUser? user;
}
