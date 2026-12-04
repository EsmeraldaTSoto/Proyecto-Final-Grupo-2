/// Valor que se envía al API por un campo opcional de formulario. Vacío se
/// omite (null), salvo que el registro ya tuviera un valor en [previous]:
/// entonces se envía '' para borrarlo.
String? optionalText(String text, [String? previous]) {
  final value = text.trim();
  if (value.isEmpty && (previous == null || previous.isEmpty)) return null;
  return value;
}
