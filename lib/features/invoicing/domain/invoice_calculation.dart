/// Totales que devuelve POST /facturas/calcular antes de emitir.
class InvoiceCalculation {
  const InvoiceCalculation({
    required this.subtotal,
    required this.discounts,
    required this.totalItbis,
    required this.total,
    required this.validForEmission,
    this.warnings = const [],
  });

  factory InvoiceCalculation.fromJson(Map<String, dynamic> json) {
    double number(Object? value) => double.tryParse('${value ?? 0}') ?? 0;
    final warnings = json['avisos'];
    return InvoiceCalculation(
      subtotal: number(json['subtotal']),
      discounts: number(json['descuentos']),
      totalItbis: number(json['total_itbis']),
      total: number(json['total']),
      validForEmission: json['valida_para_emitir'] != false,
      warnings: warnings is List ? [for (final w in warnings) '$w'] : const [],
    );
  }

  final double subtotal;
  final double discounts;
  final double totalItbis;
  final double total;
  final bool validForEmission;
  final List<String> warnings;
}
