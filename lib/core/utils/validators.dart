/// Validadores compartidos para `TextFormField.validator`.
/// Devuelven `null` si el valor es válido o el mensaje de error en español.
abstract final class Validators {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// `true` si [value] tiene forma de correo (ignora espacios a los lados).
  static bool isEmail(String value) => _emailPattern.hasMatch(value.trim());

  /// Campo obligatorio. Se pasa el mensaje completo para respetar el género:
  /// `'El nombre es obligatorio.'`, `'La clave es obligatoria.'`.
  static String? notEmpty(
    String? value, [
    String message = 'Este campo es obligatorio.',
  ]) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  /// Correo. Con [optional] en true, un campo vacío es válido.
  static String? email(String? value, {bool optional = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return optional ? null : 'El correo es obligatorio.';
    }
    return isEmail(text) ? null : 'Escribe un correo válido.';
  }
}
