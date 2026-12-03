// Esmeralda Soto 2024-1861

/// Validadores de los formularios de cuenta.
abstract final class AuthValidators {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? notEmpty(String? value, [String label = 'Este campo']) {
    if (value == null || value.trim().isEmpty) return '$label es obligatorio.';
    return null;
  }

  static String? email(String? value) {
    final empty = notEmpty(value, 'El correo');
    if (empty != null) return empty;
    if (!_emailPattern.hasMatch(value!.trim())) {
      return 'Escribe un correo válido.';
    }
    return null;
  }

  /// La API exige mínimo 6 caracteres.
  static String? password(String? value, [String label = 'La clave']) {
    if (value == null || value.isEmpty) return '$label es obligatoria.';
    if (value.length < 6) return '$label debe tener al menos 6 caracteres.';
    return null;
  }

  static String? Function(String?) confirm(String Function() original) {
    return (value) {
      if (value == null || value.isEmpty) return 'Confirma la clave.';
      if (value != original()) return 'Las claves no coinciden.';
      return null;
    };
  }
}
