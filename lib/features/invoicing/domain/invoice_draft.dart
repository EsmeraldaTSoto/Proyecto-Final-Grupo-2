import 'package:billify/features/clients/domain/client.dart';
import 'package:billify/features/invoicing/domain/invoice_totals_calculator.dart';
import 'package:billify/features/products/domain/product.dart';

// Tipos de comprobante fiscal electrónico (e-CF) soportados.
enum InvoiceType {
  creditoFiscal(31, 'E31 - Crédito Fiscal'),
  consumo(32, 'E32 - Consumo');

  const InvoiceType(this.code, this.label);

  final int code;
  final String label;
}

// Estados del ciclo de emisión y polling ante la DGII.
enum InvoiceEmissionStatus {
  draft,
  capturingLocation,
  sending,
  polling,
  pending,
  accepted,
  rejected,
  error,
}

// Línea de detalle dentro de un borrador de factura.
class InvoiceDraftItem {
  const InvoiceDraftItem({
    required this.product,
    required this.quantity,
    this.unitPriceOverride,
    this.discount = 0,
  });

  final Product product;
  final double quantity;
  final double? unitPriceOverride;
  final double discount;

  // Precio unitario efectivo sin ITBIS.
  double get unitPrice => InvoiceTotalsCalculator.calculateUnitPrice(this);

  // Monto bruto antes de descuento e impuestos.
  double get grossAmount => InvoiceTotalsCalculator.calculateGrossAmount(this);

  // Base imponible luego de aplicar el descuento de la línea.
  double get taxableAmount =>
      InvoiceTotalsCalculator.calculateTaxableAmount(this);

  // Monto de ITBIS calculado según `product.itbisRate` (18, 16 o 0).
  // Sin tasa no se suma nada, e InvoiceDraft impide emitir en ese caso.
  double get itbisAmount => InvoiceTotalsCalculator.calculateItbisAmount(this);

  // Total de la línea con ITBIS incluido.
  double get total => InvoiceTotalsCalculator.calculateLineTotal(this);

  InvoiceDraftItem copyWith({
    Product? product,
    double? quantity,
    double? unitPriceOverride,
    double? discount,
  }) {
    return InvoiceDraftItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      unitPriceOverride: unitPriceOverride ?? this.unitPriceOverride,
      discount: discount ?? this.discount,
    );
  }
}

// Borrador de factura compartido entre Rol 4 (UI) y Rol 5 (GPS, envío y polling).
class InvoiceDraft {
  const InvoiceDraft({
    this.type = InvoiceType.consumo,
    this.client,
    this.items = const [],
    this.notes = '',
    this.latitude,
    this.longitude,
  });

  final InvoiceType type;
  final Client? client;
  final List<InvoiceDraftItem> items;
  final String notes;
  final double? latitude;
  final double? longitude;

  // Resumen completo calculado por InvoiceTotalsCalculator.
  InvoiceTotalsSummary get totalsSummary =>
      InvoiceTotalsCalculator.calculate(items);

  // Desglose de ITBIS agrupado por tasa (18, 16, 0).
  Map<int, double> get itbisByRate => totalsSummary.itbisByRate;

  // Subtotal sin ITBIS (después de descuentos por línea).
  double get subtotal => totalsSummary.subtotal;

  // Total de descuentos aplicados en todas las líneas.
  double get totalDiscount => totalsSummary.totalDiscount;

  // Total de ITBIS acumulado.
  double get totalItbis => totalsSummary.totalItbis;

  // Monto total a facturar (subtotal + ITBIS).
  double get total => totalsSummary.total;

  // Indica si tiene coordenadas GPS válidas para guardar en la factura.
  bool get hasLocation => latitude != null && longitude != null;

  // Indica si algún producto no trae tasa de ITBIS desde el API.
  bool get hasMissingItbis =>
      items.any((item) => item.product.itbisRate == null);

  // Indica si la factura cumple los requisitos mínimos para emitirse.
  bool get isReadyToEmit {
    if (items.isEmpty || hasMissingItbis) return false;
    if (type == InvoiceType.creditoFiscal) {
      return client != null && client!.hasValidRnc;
    }
    return true;
  }

  InvoiceDraft copyWith({
    InvoiceType? type,
    Client? client,
    bool clearClient = false,
    List<InvoiceDraftItem>? items,
    String? notes,
    double? latitude,
    double? longitude,
  }) {
    return InvoiceDraft(
      type: type ?? this.type,
      client: clearClient ? null : (client ?? this.client),
      items: items ?? this.items,
      notes: notes ?? this.notes,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }
}
