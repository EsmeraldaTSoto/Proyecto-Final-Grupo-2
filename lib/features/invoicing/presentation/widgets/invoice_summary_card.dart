import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoice_totals_calculator.dart';
import 'package:flutter/material.dart';

/// Card de resumen financiero que desglosa Subtotal, Descuentos, ITBIS por tasa y Total general.
class InvoiceSummaryCard extends StatelessWidget {
  const InvoiceSummaryCard({super.key, required this.draft});

  final InvoiceDraft draft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = InvoiceTotalsCalculator.calculate(draft.items);
    final hasDiscount = summary.totalDiscount > 0;
    final grossSubtotal = summary.subtotal + summary.totalDiscount;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calculate_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Resumen de Totales e ITBIS',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            if (hasDiscount) ...[
              _SummaryRow(
                label: 'Subtotal Bruto',
                value: 'RD\$ ${grossSubtotal.toStringAsFixed(2)}',
              ),
              const SizedBox(height: 6),
              _SummaryRow(
                label: 'Descuento Total',
                value: '-RD\$ ${summary.totalDiscount.toStringAsFixed(2)}',
                valueColor: Colors.orange[800],
              ),
              const SizedBox(height: 6),
              _SummaryRow(
                label: 'Subtotal Neto (sin ITBIS)',
                value: 'RD\$ ${summary.subtotal.toStringAsFixed(2)}',
              ),
            ] else ...[
              _SummaryRow(
                label: 'Subtotal (sin ITBIS)',
                value: 'RD\$ ${summary.subtotal.toStringAsFixed(2)}',
              ),
            ],
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'ITBIS Acumulado',
              value: 'RD\$ ${summary.totalItbis.toStringAsFixed(2)}',
            ),
            if (summary.itbisByRate.isNotEmpty) ...[
              const SizedBox(height: 4),
              ...summary.itbisByRate.entries.map((entry) {
                final rate = entry.key;
                final amount = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(left: 12.0, top: 2.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          rate > 0 ? '• ITBIS $rate%' : '• Exento (0%)',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            'RD\$ ${amount.toStringAsFixed(2)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const Divider(height: 20),
            _SummaryRow(
              label: 'Total General a Pagar',
              value: 'RD\$ ${summary.total.toStringAsFixed(2)}',
              isBold: true,
              fontSize: 18,
              valueColor: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.fontSize = 14,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool isBold;
  final double fontSize;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
      color: valueColor,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(value, style: style),
          ),
        ),
      ],
    );
  }
}
