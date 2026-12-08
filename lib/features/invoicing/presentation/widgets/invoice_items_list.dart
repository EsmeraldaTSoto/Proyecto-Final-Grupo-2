import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoice_totals_calculator.dart';
import 'package:flutter/material.dart';

/// Lista interactiva de productos/servicios agregados a la factura actual.
class InvoiceItemsList extends StatelessWidget {
  const InvoiceItemsList({
    super.key,
    required this.items,
    required this.onRemoveItem,
    required this.onQuantityChanged,
  });

  final List<InvoiceDraftItem> items;
  final ValueChanged<int> onRemoveItem;
  final void Function(int index, double newQuantity) onQuantityChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.colorScheme.outlineVariant,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 8),
            Text(
              'No hay productos agregados a la factura',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = items[index];
        final rate = InvoiceTotalsCalculator.getEffectiveItbisRate(item);
        final lineTotal = InvoiceTotalsCalculator.calculateLineTotal(item);
        final unitPrice = InvoiceTotalsCalculator.calculateUnitPrice(item);

        return Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.product.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Chip(
                                label: Text(
                                  rate > 0 ? 'ITBIS $rate%' : 'Exento (0%)',
                                ),
                                padding: EdgeInsets.zero,
                                labelStyle: TextStyle(
                                  fontSize: 10,
                                  color: rate > 0
                                      ? theme.colorScheme.onSecondaryContainer
                                      : Colors.grey[800],
                                ),
                                visualDensity: VisualDensity.compact,
                                backgroundColor: rate > 0
                                    ? theme.colorScheme.secondaryContainer
                                    : Colors.grey[200],
                              ),
                              if (item.discount > 0)
                                Chip(
                                  label: Text(
                                    '-RD\$ ${item.discount.toStringAsFixed(2)}',
                                  ),
                                  padding: EdgeInsets.zero,
                                  labelStyle: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.white,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: Colors.orange,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => onRemoveItem(index),
                      tooltip: 'Eliminar producto',
                    ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Controles de modificación rápida de cantidad
                    Expanded(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: item.quantity > 1
                                ? () => onQuantityChanged(
                                    index,
                                    item.quantity - 1,
                                  )
                                : null,
                            tooltip: 'Reducir cantidad',
                          ),
                          Flexible(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4.0,
                              ),
                              child: Text(
                                '${item.quantity.toStringAsFixed(1)} x RD\$ ${unitPrice.toStringAsFixed(2)}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () =>
                                onQuantityChanged(index, item.quantity + 1),
                            tooltip: 'Aumentar cantidad',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'RD\$ ${lineTotal.toStringAsFixed(2)}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
