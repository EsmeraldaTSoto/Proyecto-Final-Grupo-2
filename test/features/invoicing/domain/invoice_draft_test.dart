import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'calcula ITBIS reducido (16%), exento (0%) y limita descuento mayor al bruto',
        () {
      final draft16 = InvoiceDraft(
        items: [
          InvoiceDraftItem(
            product: const Product(
              id: 'p1',
              name: 'Producto 16',
              price: 100,
              itbisRate: 16,
            ),
            quantity: 2,
          ),
        ],
      );
      expect(draft16.totalItbis, closeTo(32, 0.001));
      expect(draft16.total, closeTo(232, 0.001));
      expect(draft16.isReadyToEmit, isTrue);

      final draft0 = InvoiceDraft(
        items: [
          InvoiceDraftItem(
            product: const Product(
              id: 'p2',
              name: 'Producto Exento',
              price: 100,
              itbisRate: 0,
            ),
            quantity: 2,
          ),
        ],
      );
      expect(draft0.totalItbis, closeTo(0, 0.001));
      expect(draft0.total, closeTo(200, 0.001));
      expect(draft0.isReadyToEmit, isTrue);

      final clampedDiscountDraft = InvoiceDraft(
        items: [
          InvoiceDraftItem(
            product: const Product(
              id: 'p3',
              name: 'Producto Descuento Alto',
              price: 100,
              itbisRate: 18,
            ),
            quantity: 2,
            discount: 250,
          ),
        ],
      );
      expect(clampedDiscountDraft.totalItbis, closeTo(0, 0.001));
      expect(clampedDiscountDraft.total, closeTo(0, 0.001));
    },
  );
}