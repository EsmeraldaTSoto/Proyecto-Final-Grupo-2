import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/clients/domain/client.dart';
import 'package:billify/features/drafts/data/drafts_repository.dart';
import 'package:billify/features/drafts/domain/saved_draft.dart';
import 'package:billify/features/invoicing/data/invoicing_repository.dart';
import 'package:billify/features/invoicing/domain/invoice_calculation.dart';
import 'package:billify/features/invoicing/presentation/widgets/calculation_confirm_dialog.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoicing_controller.dart';
import 'package:billify/features/invoicing/presentation/widgets/client_selector_tile.dart';
import 'package:billify/features/invoicing/presentation/widgets/emission_status_dialog.dart';
import 'package:billify/features/invoicing/presentation/widgets/invoice_items_list.dart';
import 'package:billify/features/invoicing/presentation/widgets/invoice_summary_card.dart';
import 'package:billify/features/invoicing/presentation/widgets/product_picker_dialog.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pantalla principal del flujo de emisión de facturas electrónicas (Rol 4).
class InvoicingScreen extends ConsumerStatefulWidget {
  const InvoicingScreen({this.resume, super.key});

  /// Borrador a retomar (llega como `extra` de la ruta).
  final SavedDraft? resume;

  @override
  ConsumerState<InvoicingScreen> createState() => _InvoicingScreenState();
}

class _InvoicingScreenState extends ConsumerState<InvoicingScreen> {
  InvoiceDraft _draft = const InvoiceDraft();
  final _notesController = TextEditingController();
  bool _calculating = false;
  bool _savingDraft = false;

  /// Id y nombre del borrador abierto; null si la factura es nueva.
  String? _draftId;
  String _draftName = '';

  @override
  void initState() {
    super.initState();
    final resume = widget.resume;
    if (resume != null) {
      _draft = resume.toInvoiceDraft();
      _notesController.text = resume.notes;
      _draftId = resume.id;
      _draftName = resume.name;
    }
  }

  Future<void> _saveDraft() async {
    final nameController = TextEditingController(
      text: _draftName.isNotEmpty
          ? _draftName
          : 'Borrador ${MaterialLocalizations.of(context).formatShortDate(DateTime.now())}',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Guardar borrador'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(nameController.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    nameController.dispose();
    if (name == null || name.isEmpty || !mounted) return;

    setState(() => _savingDraft = true);
    try {
      final id = await ref
          .read(draftsRepositoryProvider)
          .save(
            _draft.copyWith(notes: _notesController.text.trim()),
            name,
            id: _draftId,
          );
      if (!mounted) return;
      setState(() {
        _draftId = id.isEmpty ? _draftId : id;
        _draftName = name;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Borrador guardado.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiException.from(error).message),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _updateType(InvoiceType type) {
    setState(() {
      _draft = _draft.copyWith(
        type: type,
        clearClient: type == InvoiceType.consumo && _draft.client == null,
      );
    });
  }

  void _selectClient(Client client) {
    setState(() {
      _draft = _draft.copyWith(client: client);
    });
  }

  void _clearClient() {
    setState(() {
      _draft = _draft.copyWith(clearClient: true);
    });
  }

  void _addItem(Product product, double quantity, double discount) {
    final existingIndex = _draft.items.indexWhere(
      (item) => item.product.id == product.id,
    );
    final updatedItems = List<InvoiceDraftItem>.from(_draft.items);

    if (existingIndex >= 0) {
      final existing = updatedItems[existingIndex];
      updatedItems[existingIndex] = existing.copyWith(
        quantity: existing.quantity + quantity,
        discount: discount > 0 ? discount : existing.discount,
      );
    } else {
      updatedItems.add(
        InvoiceDraftItem(
          product: product,
          quantity: quantity,
          discount: discount,
        ),
      );
    }

    setState(() {
      _draft = _draft.copyWith(items: updatedItems);
    });
  }

  void _removeItem(int index) {
    final updated = List<InvoiceDraftItem>.from(_draft.items)..removeAt(index);
    setState(() {
      _draft = _draft.copyWith(items: updated);
    });
  }

  void _updateQuantity(int index, double newQuantity) {
    if (newQuantity <= 0) return;
    final updatedItems = List<InvoiceDraftItem>.from(_draft.items);
    updatedItems[index] = updatedItems[index].copyWith(quantity: newQuantity);
    setState(() {
      _draft = _draft.copyWith(items: updatedItems);
    });
  }

  void _resetForm() {
    setState(() {
      _draft = const InvoiceDraft();
      _notesController.clear();
      _draftId = null;
      _draftName = '';
    });
  }

  void _openEmissionStatusDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => EmissionStatusDialog(onReset: _resetForm),
    );
  }

  Future<void> _emitInvoice() async {
    // Validaciones del formulario
    if (_draft.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debe agregar al menos un producto a la factura.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_draft.type.requiresRnc && !_draft.isReadyToEmit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _draft.type == InvoiceType.gubernamental
                ? 'La factura e-CF Tipo 45 (Gubernamental) requiere un cliente con RNC de entidad del Estado (empieza con 4).'
                : 'La factura e-CF Tipo ${_draft.type.code} requiere un cliente con RNC/Cédula válido.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final finalDraft = _draft.copyWith(notes: _notesController.text.trim());

    // Totales oficiales del API (POST /facturas/calcular) antes de emitir.
    setState(() => _calculating = true);
    final InvoiceCalculation calculation;
    try {
      calculation = await ref
          .read(invoicingRepositoryProvider)
          .calculate(finalDraft);
    } catch (error) {
      if (!mounted) return;
      setState(() => _calculating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiException.from(error).message),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _calculating = false);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => CalculationConfirmDialog(calculation: calculation),
    );
    if (confirmed != true || !mounted) return;

    // Iniciar emisión en el controlador del Rol 5
    ref.read(invoicingControllerProvider.notifier).emitDraft(finalDraft);

    // Abrir diálogo de progreso y resultado
    _openEmissionStatusDialog();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emissionState = ref.watch(invoicingControllerProvider);

    // Si se emitió un borrador retomado y la DGII lo aceptó, ya no hace falta.
    ref.listen(invoicingControllerProvider, (previous, next) {
      final draftId = _draftId;
      if (draftId == null ||
          next.status != InvoiceEmissionStatus.accepted ||
          previous?.status == InvoiceEmissionStatus.accepted) {
        return;
      }
      _draftId = null;
      ref.read(draftsRepositoryProvider).delete(draftId).ignore();
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Emitir Factura (e-CF)'),
        actions: [
          if (_draft.items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.save_outlined),
              tooltip: 'Guardar borrador',
              onPressed: _savingDraft || emissionState.isBusy
                  ? null
                  : _saveDraft,
            ),
          if (_draft.items.isNotEmpty || _draft.client != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Limpiar Borrador',
              onPressed: _resetForm,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Selector de Tipo de e-CF (31 vs 32)
            Text(
              'Tipo de Comprobante Fiscal',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<InvoiceType>(
              // La clave cambia con el tipo para reflejar Limpiar y Retomar.
              key: ValueKey(_draft.type),
              initialValue: _draft.type,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                helperText: _draft.type.isItbisExempt
                    ? 'Exento de ITBIS: se emite al 0 %.'
                    : null,
              ),
              items: [
                for (final type in InvoiceType.values)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: (type) {
                if (type != null) _updateType(type);
              },
            ),
            const SizedBox(height: 16),

            // 2. Cliente Selector
            Text(
              'Cliente Receptor',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            ClientSelectorTile(
              selectedClient: _draft.client,
              isRequired: _draft.type.requiresRnc,
              onClientSelected: _selectClient,
              onClientCleared: _clearClient,
            ),
            const SizedBox(height: 16),

            // 3. Selección y Lista de Productos
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Items de Factura (${_draft.items.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    final result = await showDialog(
                      context: context,
                      builder: (_) => const ProductPickerDialog(),
                    );
                    if (result is Map<String, dynamic>) {
                      _addItem(
                        result['product'] as Product,
                        result['quantity'] as double,
                        result['discount'] as double,
                      );
                    }
                  },
                  icon: const Icon(Icons.add_shopping_cart, size: 18),
                  label: const Text('Agregar Item'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            InvoiceItemsList(
              items: _draft.items,
              onRemoveItem: _removeItem,
              onQuantityChanged: _updateQuantity,
            ),
            const SizedBox(height: 16),

            // 4. Notas Adicionales
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Notas / Observaciones',
                hintText:
                    'Comentarios adicionales para la DGII o el cliente...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 5. Resumen Financiero e ITBIS
            InvoiceSummaryCard(draft: _draft),
            const SizedBox(height: 24),

            // Aviso de Límite de Emisiones (Rate Limit)
            if (emissionState.isRateLimited) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.orange.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, color: Colors.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Límite de emisiones alcanzado. Espera ${emissionState.rateLimitSecondsRemaining} s para volver a emitir.',
                        style: const TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Botón para retomar diálogo cuando hay factura pendiente en DGII
            if (emissionState.hasPendingInvoice) ...[
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _openEmissionStatusDialog,
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.schedule),
                  label: const Text('Ver estado de la factura'),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // 6. Botón de Emisión
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: emissionState.canEmitDraft(_draft) && !_calculating
                    ? _emitInvoice
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.send_rounded),
                label: Text(
                  emissionState.isRateLimited
                      ? 'ESPERE ${emissionState.rateLimitSecondsRemaining}s'
                      : _calculating
                      ? 'CALCULANDO TOTALES…'
                      : 'EMITIR FACTURA ELECTRONICA',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
