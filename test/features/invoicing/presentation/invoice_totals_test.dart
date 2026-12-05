import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/presentation/invoice_totals_calculator.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InvoiceTotalsCalculator - Cálculo Puro de Totales e ITBIS (Rol 4)', () {
    test('Cálculo de ítem individual con ITBIS estándar del 18%', () {
      const product = Product(
        id: '1',
        name: 'Laptop Dell',
        price: 1000.0,
        itbisRate: 18,
      );

      const item = InvoiceDraftItem(
        product: product,
        quantity: 2.5, // Cantidad decimal
      );

      final gross = InvoiceTotalsCalculator.calculateGrossAmount(item);
      final taxable = InvoiceTotalsCalculator.calculateTaxableAmount(item);
      final itbis = InvoiceTotalsCalculator.calculateItbisAmount(item);
      final lineTotal = InvoiceTotalsCalculator.calculateLineTotal(item);

      expect(gross, equals(2500.0)); // 1000 * 2.5
      expect(taxable, equals(2500.0));
      expect(itbis, equals(450.0)); // 2500 * 0.18
      expect(lineTotal, equals(2950.0)); // 2500 + 450
    });

    test('Aplicación correcta de descuento por ítem y redondeo a 2 decimales', () {
      const product = Product(
        id: '2',
        name: 'Monitor 4K',
        price: 350.33,
        itbisRate: 18,
      );

      const item = InvoiceDraftItem(
        product: product,
        quantity: 3,
        discount: 50.0,
      );

      final gross = InvoiceTotalsCalculator.calculateGrossAmount(item); // 350.33 * 3 = 1050.99
      final taxable = InvoiceTotalsCalculator.calculateTaxableAmount(item); // 1050.99 - 50 = 1000.99
      final itbis = InvoiceTotalsCalculator.calculateItbisAmount(item); // 1000.99 * 0.18 = 180.1782 -> 180.18
      final lineTotal = InvoiceTotalsCalculator.calculateLineTotal(item); // 1000.99 + 180.18 = 1181.17

      expect(gross, equals(1050.99));
      expect(taxable, equals(1000.99));
      expect(itbis, equals(180.18));
      expect(lineTotal, equals(1181.17));
    });

    test('Manejo de productos exentos de ITBIS (0% o null)', () {
      const productExento = Product(
        id: '3',
        name: 'Pan Integral',
        price: 150.0,
        itbisRate: 0, // Exento 0%
      );

      const productNullRate = Product(
        id: '4',
        name: 'Servicio Genérico',
        price: 500.0,
        itbisRate: null, // Sin tasa definida -> asume 0%
      );

      const itemExento = InvoiceDraftItem(product: productExento, quantity: 2);
      const itemNull = InvoiceDraftItem(product: productNullRate, quantity: 1);

      expect(InvoiceTotalsCalculator.calculateItbisAmount(itemExento), equals(0.0));
      expect(InvoiceTotalsCalculator.calculateItbisAmount(itemNull), equals(0.0));
      expect(InvoiceTotalsCalculator.getEffectiveItbisRate(itemNull), equals(0));
    });

    test('Manejo de tasa diferenciada de ITBIS del 16%', () {
      const product16 = Product(
        id: '5',
        name: 'Café Molido',
        price: 200.0,
        itbisRate: 16,
      );

      const item = InvoiceDraftItem(product: product16, quantity: 5);

      final taxable = InvoiceTotalsCalculator.calculateTaxableAmount(item); // 1000.0
      final itbis = InvoiceTotalsCalculator.calculateItbisAmount(item); // 1000 * 0.16 = 160.0

      expect(taxable, equals(1000.0));
      expect(itbis, equals(160.0));
    });

    test('Cálculo completo de la factura con múltiples tasas (18%, 16%, 0%) y descuentos', () {
      const p1 = Product(id: '1', name: 'Item 18%', price: 100.0, itbisRate: 18);
      const p2 = Product(id: '2', name: 'Item 16%', price: 200.0, itbisRate: 16);
      const p3 = Product(id: '3', name: 'Item Exento', price: 50.0, itbisRate: 0);

      final items = [
        const InvoiceDraftItem(product: p1, quantity: 2, discount: 20.0), // Taxable: 180, ITBIS(18%): 32.4
        const InvoiceDraftItem(product: p2, quantity: 1, discount: 0.0),  // Taxable: 200, ITBIS(16%): 32.0
        const InvoiceDraftItem(product: p3, quantity: 4, discount: 10.0), // Taxable: 190, ITBIS(0%): 0.0
      ];

      final summary = InvoiceTotalsCalculator.calculate(items);

      // Subtotal = 180 + 200 + 190 = 570.0
      expect(summary.subtotal, equals(570.0));
      // Descuento total = 20 + 0 + 10 = 30.0
      expect(summary.totalDiscount, equals(30.0));
      // Total ITBIS = 32.4 + 32.0 + 0 = 64.4
      expect(summary.totalItbis, equals(64.4));
      // Total General = 570.0 + 64.4 = 634.4
      expect(summary.total, equals(634.4));

      // Verificación por tasas agrupables
      expect(summary.itbisByRate[18], equals(32.4));
      expect(summary.itbisByRate[16], equals(32.0));
      expect(summary.itbisByRate[0], equals(0.0));
    });

    test('Factura vacía devuelve ceros', () {
      final summary = InvoiceTotalsCalculator.calculate([]);
      expect(summary.subtotal, equals(0.0));
      expect(summary.totalDiscount, equals(0.0));
      expect(summary.totalItbis, equals(0.0));
      expect(summary.total, equals(0.0));
      expect(summary.itbisByRate, isEmpty);
    });
  });
}
