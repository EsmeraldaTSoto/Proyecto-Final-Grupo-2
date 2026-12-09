import 'package:billify/core/utils/formatters.dart';
import 'package:billify/features/invoicing/domain/invoice_calculation.dart';
import 'package:flutter/material.dart';

/// Muestra los totales calculados por el API y pide confirmar la emisión.
/// Devuelve `true` si el usuario confirma.
class CalculationConfirmDialog extends StatelessWidget {
  const CalculationConfirmDialog({required this.calculation, super.key});

  final InvoiceCalculation calculation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calc = calculation;

    Widget row(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value,
            style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null,
          ),
        ],
      ),
    );

    return AlertDialog(
      title: const Text('Confirmar emisión'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Totales calculados por el servidor:',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (calc.discounts > 0)
              row('Descuentos', '-${formatMoney(calc.discounts)}'),
            row('Subtotal (sin ITBIS)', formatMoney(calc.subtotal)),
            row('ITBIS', formatMoney(calc.totalItbis)),
            const Divider(),
            row('Total', formatMoney(calc.total), bold: true),
            if (calc.warnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final warning in calc.warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Text(warning)),
                    ],
                  ),
                ),
            ],
            if (!calc.validForEmission) ...[
              const SizedBox(height: 8),
              Text(
                'Corrige los avisos antes de emitir.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: calc.validForEmission
              ? () => Navigator.of(context).pop(true)
              : null,
          child: const Text('Emitir'),
        ),
      ],
    );
  }
}
