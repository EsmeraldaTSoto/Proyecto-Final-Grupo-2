import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  InvoiceDraft draftWith(int? rate) => InvoiceDraft(
    items: [
      InvoiceDraftItem(
        product: Product(id: 'p1', name: 'Mouse', price: 100, itbisRate: rate),
        quantity: 2,
      ),
    ],
  );

  test('calcula el ITBIS con la tasa del producto', () {
    final draft = draftWith(18);

    expect(draft.totalItbis, closeTo(36, 0.001));
    expect(draft.total, closeTo(236, 0.001));
    expect(draft.isReadyToEmit, isTrue);
  });

  test('no deja emitir si a un producto le falta la tasa', () {
    final draft = draftWith(null);

    expect(draft.hasMissingItbis, isTrue);
    expect(draft.isReadyToEmit, isFalse);
  });
}
