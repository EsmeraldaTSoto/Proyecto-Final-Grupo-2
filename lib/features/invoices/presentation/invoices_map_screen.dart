// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/formatters.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:billify/features/invoices/invoices_routes.dart';
import 'package:billify/features/invoices/presentation/widgets/invoice_map_parts.dart';
import 'package:billify/features/invoices/presentation/widgets/invoice_status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

/// Mapa con un marcador por factura, en el lugar donde se emitió
/// (la ubicación que guarda el rol 5 al emitir).
class InvoicesMapScreen extends ConsumerStatefulWidget {
  const InvoicesMapScreen({super.key});

  @override
  ConsumerState<InvoicesMapScreen> createState() => _InvoicesMapScreenState();
}

class _InvoicesMapScreenState extends ConsumerState<InvoicesMapScreen> {
  List<Invoice>? _invoices;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _invoices = null;
    });
    try {
      final invoices = await ref
          .read(invoicesRepositoryProvider)
          .listWithLocation();
      if (!mounted) return;
      setState(() => _invoices = invoices);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiException.from(error).message);
    }
  }

  void _showInvoice(Invoice invoice) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        final date = invoice.date;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(invoice.ncf, style: textTheme.titleLarge),
                    ),
                    InvoiceStatusChip(invoice: invoice),
                  ],
                ),
                const SizedBox(height: 4),
                Text(invoice.receiverLabel),
                if (date != null)
                  Text(
                    MaterialLocalizations.of(
                      sheetContext,
                    ).formatMediumDate(date),
                    style: textTheme.bodySmall,
                  ),
                const SizedBox(height: 8),
                Text(
                  formatMoney(invoice.total),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      context.push<void>(InvoiceRoutes.detail(invoice.id));
                    },
                    child: const Text('Ver detalle'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Mapa de facturas'),
      actions: [
        IconButton(
          tooltip: 'Actualizar',
          icon: const Icon(Icons.refresh),
          onPressed: _invoices == null && _error == null ? null : _load,
        ),
      ],
    ),
    body: _buildContent(),
  );

  Widget _buildContent() {
    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    final invoices = _invoices;
    if (invoices == null) {
      return const LoadingView(message: 'Cargando ubicaciones…');
    }

    final points = [
      for (final invoice in invoices)
        LatLng(invoice.latitude!, invoice.longitude!),
    ];

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: points.isEmpty ? defaultMapCenter : points.first,
            initialZoom: points.isEmpty ? 11 : 14,
            // Encuadra todos los marcadores cuando hay más de uno.
            initialCameraFit: points.length > 1
                ? CameraFit.coordinates(
              coordinates: points,
              padding: const EdgeInsets.all(48),
              maxZoom: 16,
            )
                : null,
          ),
          children: [
            invoiceTileLayer(),
            MarkerLayer(
              markers: [
                for (final invoice in invoices)
                  invoiceMarker(
                    context,
                    invoice,
                    onTap: () => _showInvoice(invoice),
                  ),
              ],
            ),
            invoiceMapAttribution(),
          ],
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                invoices.isEmpty
                    ? 'Ninguna factura tiene ubicación todavía.'
                    : '${invoices.length} '
                    '${invoices.length == 1 ? 'factura' : 'facturas'} '
                    'en el mapa. Toca un marcador para ver la factura.',
              ),
            ),
          ),
        ),
      ],
    );
  }
}