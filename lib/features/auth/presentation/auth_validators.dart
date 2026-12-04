// Esmeralda Soto 2024-1861

/// Validadores de los formularios de cuenta.
abstract final class AuthValidators {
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
