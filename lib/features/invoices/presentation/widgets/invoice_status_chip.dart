// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:flutter/material.dart';

/// Color del estado, tomado del tema para que funcione en modo oscuro.
Color invoiceStatusColor(BuildContext context, Invoice invoice) {
  final scheme = Theme.of(context).colorScheme;
  if (invoice.cancelled) return scheme.outline;
  return switch (invoice.status) {
    InvoiceStatus.accepted => scheme.primary,
    InvoiceStatus.acceptedWithNotes => scheme.tertiary,
    InvoiceStatus.rejected => scheme.error,
    InvoiceStatus.sent || InvoiceStatus.unknown => scheme.outline,
  };
}

/// Texto del estado ("Anulada" tiene prioridad sobre el estado DGII).
String invoiceStatusLabel(Invoice invoice) =>
    invoice.cancelled ? 'Anulada' : invoice.status.label;

/// Etiqueta pequeña con el estado de la factura en la DGII.
class InvoiceStatusChip extends StatelessWidget {
  const InvoiceStatusChip({required this.invoice, super.key});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final color = invoiceStatusColor(context, invoice);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        invoiceStatusLabel(invoice),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}