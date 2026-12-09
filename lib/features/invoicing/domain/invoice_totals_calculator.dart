import 'package:billify/features/invoicing/domain/invoice_draft.dart';

/// Resultado del cálculo puro de totales e ITBIS de una factura.
class InvoiceTotalsSummary {
  const InvoiceTotalsSummary({
    required this.subtotal,
    required this.totalDiscount,
    required this.totalItbis,
    required this.total,
    required this.itbisByRate,
  });

  /// Subtotal acumulado (monto imponible sin ITBIS).
  final double subtotal;

  /// Descuento total aplicado en todas las líneas.
  final double totalDiscount;

  /// Monto total de ITBIS acumulado.
  final double totalItbis;

  /// Monto total a pagar (subtotal + ITBIS).
  final double total;

  /// Desglose de ITBIS acumulado agrupado por tasa (ej: 18 -> monto, 16 -> monto, 0 -> monto).
  final Map<int, double> itbisByRate;
}

/// Lógica pura para el cálculo de totales, descuentos e ITBIS según normativa DGII (Rol 4).
abstract final class InvoiceTotalsCalculator {
  /// Redondea un valor numérico a 2 decimales usando precisión matemática estándar.
  static double round2(double value) {
    return double.parse(value.toStringAsFixed(2));
  }

  /// Obtiene la tasa de ITBIS efectiva del producto (si es null, asume 0% exento).
  static int getEffectiveItbisRate(InvoiceDraftItem item) {
    return item.product.itbisRate ?? 0;
  }

  /// Calcula el precio unitario efectivo (usa override si existe, o precio del producto).
  static double calculateUnitPrice(InvoiceDraftItem item) {
    return item.unitPriceOverride ?? item.product.price;
  }

  /// Monto bruto de una línea (precio unitario * cantidad).
  static double calculateGrossAmount(InvoiceDraftItem item) {
    final unitPrice = calculateUnitPrice(item);
    return round2(unitPrice * item.quantity);
  }

  /// Monto imponible de una línea luego de aplicar descuento.
  static double calculateTaxableAmount(InvoiceDraftItem item) {
    final gross = calculateGrossAmount(item);
    final taxable = gross - item.discount;
    return round2(taxable < 0 ? 0 : taxable);
  }

  /// Monto de ITBIS de una línea según su tasa (18%, 16%, 0%).
  static double calculateItbisAmount(InvoiceDraftItem item) {
    final taxable = calculateTaxableAmount(item);
    final rate = getEffectiveItbisRate(item);
    return round2(taxable * (rate / 100.0));
  }

  /// Total de la línea (monto imponible + ITBIS).
  static double calculateLineTotal(InvoiceDraftItem item) {
    final taxable = calculateTaxableAmount(item);
    final itbis = calculateItbisAmount(item);
    return round2(taxable + itbis);
  }

  /// Calcula el resumen financiero completo para una lista de ítems de factura.
  /// Con [itbisExempt] (tipo 44) todas las líneas van al 0 %.
  static InvoiceTotalsSummary calculate(
    List<InvoiceDraftItem> items, {
    bool itbisExempt = false,
  }) {
    double subtotal = 0.0;
    double totalDiscount = 0.0;
    double totalItbis = 0.0;
    final Map<int, double> itbisByRate = {};

    for (final item in items) {
      final taxable = calculateTaxableAmount(item);
      final discount = item.discount < 0 ? 0.0 : item.discount;
      final rate = itbisExempt ? 0 : getEffectiveItbisRate(item);
      final itbis = itbisExempt ? 0.0 : calculateItbisAmount(item);

      subtotal += taxable;
      totalDiscount += discount;
      totalItbis += itbis;

      itbisByRate[rate] = (itbisByRate[rate] ?? 0.0) + itbis;
    }

    subtotal = round2(subtotal);
    totalDiscount = round2(totalDiscount);
    totalItbis = round2(totalItbis);
    final total = round2(subtotal + totalItbis);

    final roundedRates = <int, double>{};
    itbisByRate.forEach((rate, amount) {
      roundedRates[rate] = round2(amount);
    });

    return InvoiceTotalsSummary(
      subtotal: subtotal,
      totalDiscount: totalDiscount,
      totalItbis: totalItbis,
      total: total,
      itbisByRate: roundedRates,
    );
  }
}
