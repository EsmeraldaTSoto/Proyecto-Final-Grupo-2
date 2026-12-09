// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/formatters.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:billify/features/invoices/domain/invoice.dart';
import 'dart:typed_data';

import 'package:billify/features/invoices/presentation/invoice_actions.dart';
import 'package:billify/features/invoices/invoices_routes.dart';
import 'package:billify/features/invoices/presentation/debit_note_dialog.dart';
import 'package:billify/features/invoices/presentation/signature_screen.dart';
import 'package:billify/features/invoicing/data/location_service.dart';
import 'package:go_router/go_router.dart';
import 'package:billify/features/invoices/presentation/widgets/invoice_status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Detalle de una factura: estado, receptor, ítems y totales.
class InvoiceDetailScreen extends ConsumerStatefulWidget {
  const InvoiceDetailScreen({required this.invoiceId, super.key});

  final String invoiceId;

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  Invoice? _invoice;
  String? _error;

  /// Mientras se pide el link del PDF (para no tocar dos veces).
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final invoice = await ref
          .read(invoicesRepositoryProvider)
          .detail(widget.invoiceId);
      if (!mounted) return;
      setState(() => _invoice = invoice);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiException.from(error).message);
    }
  }

  Future<void> _run(
      Future<void> Function(BuildContext, WidgetRef, Invoice) action,
      ) async {
    final invoice = _invoice;
    if (invoice == null || _busy) return;
    setState(() => _busy = true);
    try {
      await action(context, ref, invoice);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Pide el link y abre la hoja de compartir. El indicador de carga se
  /// apaga antes de mostrar la hoja, no cuando se cierra.
  Future<void> _share() async {
    final invoice = _invoice;
    if (invoice == null || _busy) return;
    setState(() => _busy = true);
    InvoiceShareLink? link;
    try {
      link = await ref.read(invoiceLinkCacheProvider).linkFor(invoice.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiException.from(error).message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (link == null || !mounted) return;
    await showShareSheet(context, invoice, link);
  }

  /// Emite una nota de débito (e-CF 33) con la ubicación actual y abre la nota.
  Future<void> _debitNote() async {
    final invoice = _invoice;
    if (invoice == null || _busy) return;
    final input = await showDialog<DebitNoteInput>(
      context: context,
      builder: (_) => DebitNoteDialog(ncf: invoice.ncf),
    );
    if (input == null || !mounted) return;

    void show(String message) => ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));

    setState(() => _busy = true);
    try {
      final coords = await ref
          .read(locationServiceProvider)
          .getCurrentCoordinates();
      if (!mounted) return;
      if (coords == null) {
        show(
          'No se pudo obtener la ubicación. Verifica que el GPS y los permisos estén activos.',
        );
        return;
      }
      final noteId = await ref
          .read(invoicesRepositoryProvider)
          .issueDebitNote(
            invoice.id,
            input.toJson(
              latitude: coords.latitude,
              longitude: coords.longitude,
            ),
          );
      if (!mounted) return;
      show('Nota de débito emitida.');
      if (noteId.isNotEmpty) context.push(InvoiceRoutes.detail(noteId));
    } catch (error) {
      if (mounted) show(ApiException.from(error).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Abre el lienzo y sube la firma como adjunto (POST /facturas/{id}/adjuntos).
  Future<void> _sign() async {
    final invoice = _invoice;
    if (invoice == null || _busy) return;
    final png = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(builder: (_) => const SignatureScreen()),
    );
    if (png == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(invoicesRepositoryProvider).uploadSignature(invoice.id, png);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Firma guardada en la factura.')),
      );
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiException.from(error).message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAct = _invoice != null && !_busy;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Factura'),
        actions: [
          IconButton(
            tooltip: 'Ver PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: canAct ? () => _run(openInvoicePdf) : null,
          ),
          IconButton(
            tooltip: 'Compartir',
            icon: const Icon(Icons.share_outlined),
            onPressed: canAct ? _share : null,
          ),
        ],
        bottom: _busy
            ? const PreferredSize(
          preferredSize: Size.fromHeight(4),
          child: LinearProgressIndicator(),
        )
            : null,
      ),
      body: SafeArea(child: _buildContent()),
    );
  }

  Widget _buildContent() {
    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    final invoice = _invoice;
    if (invoice == null) return const LoadingView(message: 'Cargando factura…');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _HeaderCard(invoice: invoice, onRefreshStatus: _load),
          const SizedBox(height: 12),
          _ReceiverCard(invoice: invoice),
          const SizedBox(height: 12),
          _ItemsCard(invoice: invoice),
          const SizedBox(height: 12),
          _TotalsCard(invoice: invoice),
          if (invoice.signatureUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Section(
              title: 'Firma del cliente',
              children: [
                for (final url in invoice.signatureUrls)
                  Container(
                    height: 120,
                    // Fondo blanco: la firma es tinta negra sobre PNG transparente.
                    color: Colors.white,
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Center(child: Icon(Icons.broken_image_outlined)),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (_canIssueDebitNote(invoice)) ...[
            OutlinedButton.icon(
              onPressed: _busy ? null : _debitNote,
              icon: const Icon(Icons.post_add_outlined),
              label: const Text('Nota de débito'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : _sign,
            icon: const Icon(Icons.draw_outlined),
            label: Text(
              invoice.signatureUrls.isEmpty
                  ? 'Firma del cliente'
                  : 'Agregar otra firma',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _run(openInvoicePdf),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Ver PDF'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Compartir'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Solo facturas (no notas) aceptadas por la DGII admiten nota de débito.
bool _canIssueDebitNote(Invoice invoice) =>
    const {'31', '32', '44', '45'}.contains(invoice.type) &&
    !invoice.cancelled &&
    (invoice.status == InvoiceStatus.accepted ||
        invoice.status == InvoiceStatus.acceptedWithNotes);

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value, style: style, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.invoice, required this.onRefreshStatus});

  final Invoice invoice;
  final VoidCallback onRefreshStatus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final date = invoice.date;
    final message = invoice.dgiiMessage;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    invoice.ncf.isEmpty ? 'Sin NCF' : invoice.ncf,
                    style: textTheme.headlineSmall,
                  ),
                ),
                InvoiceStatusChip(invoice: invoice),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                invoice.typeLabel,
                if (invoice.typeName.isNotEmpty) invoice.typeName,
              ].join(' · '),
            ),
            if (date != null)
              Text(
                'Emitida el '
                    '${MaterialLocalizations.of(context).formatFullDate(date)}',
                style: textTheme.bodySmall,
              ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text('DGII: $message', style: textTheme.bodySmall),
            ],
            if (invoice.status == InvoiceStatus.sent) ...[
              const SizedBox(height: 8),
              Text(
                'La DGII todavía está procesando esta factura.',
                style: textTheme.bodySmall,
              ),
              TextButton.icon(
                onPressed: onRefreshStatus,
                icon: const Icon(Icons.refresh),
                label: const Text('Consultar estado'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReceiverCard extends StatelessWidget {
  const _ReceiverCard({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final receiver = invoice.receiver;
    return _Section(
      title: 'Cliente',
      children: [
        if (receiver.isEmpty)
          const Text('Consumidor final')
        else ...[
          if (receiver.name.isNotEmpty) Text(receiver.name),
          if (receiver.rnc != null) Text('RNC/Cédula: ${receiver.rnc}'),
          if (receiver.address.isNotEmpty)
            Text(
              receiver.address,
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ],
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.invoice});

  final Invoice invoice;

  static final NumberFormat _quantity = NumberFormat('#,##0.##', 'en_US');

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final lines = invoice.lines;

    return _Section(
      title: 'Detalle (${lines.length} '
          '${lines.length == 1 ? 'ítem' : 'ítems'})',
      children: [
        if (lines.isEmpty) const Text('La factura no trae ítems.'),
        for (final (index, line) in lines.indexed) ...[
          if (index > 0) const Divider(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.description),
                    Text(
                      '${_quantity.format(line.quantity)} × '
                          '${formatMoney(line.unitPrice)}'
                          '${line.discount > 0 ? ' − ${formatMoney(line.discount)}' : ''}'
                          ' · ITBIS ${line.itbisRate} %',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(formatMoney(line.subtotal + line.itbis)),
            ],
          ),
        ],
      ],
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final balance = invoice.balance;
    return _Section(
      title: 'Totales',
      children: [
        _Row('Subtotal', formatMoney(invoice.subtotal)),
        _Row('ITBIS', formatMoney(invoice.totalItbis)),
        const Divider(height: 16),
        _Row('Total', formatMoney(invoice.total), bold: true),
        if (balance != null && (balance - invoice.total).abs() >= 0.01)
          _Row('Saldo (con notas de crédito)', formatMoney(balance)),
      ],
    );
  }
}