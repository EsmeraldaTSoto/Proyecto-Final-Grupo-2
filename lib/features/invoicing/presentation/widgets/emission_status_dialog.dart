import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoicing_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Diálogo modal que muestra el progreso del flujo de emisión (GPS, envío, polling)
/// y el resultado final obtenido desde la DGII (Aceptada / Rechazada / Pendiente).
class EmissionStatusDialog extends ConsumerWidget {
  const EmissionStatusDialog({super.key, required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(invoicingControllerProvider);
    final theme = Theme.of(context);

    final isBusy = state.isBusy;
    final isAccepted = state.status == InvoiceEmissionStatus.accepted;
    final isPending = state.status == InvoiceEmissionStatus.pending;
    final isRejected = state.status == InvoiceEmissionStatus.rejected;
    final isError = state.status == InvoiceEmissionStatus.error;

    return PopScope(
      canPop: !isBusy,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isBusy) ...[
                const SizedBox(height: 12),
                const SizedBox(
                  width: 56,
                  height: 56,
                  child: CircularProgressIndicator(strokeWidth: 4),
                ),
                const SizedBox(height: 24),
                Text(
                  _getBusyTitle(state.status),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _getBusySubtitle(state.status),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
              ] else if (isAccepted) ...[
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.green,
                  child: Icon(Icons.check, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 16),
                Text(
                  '¡Factura Emitida con Éxito!',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.green[800],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.green.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      if (state.result?.encf != null)
                        Text(
                          'e-NCF: ${state.result!.encf}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      if (state.result?.trackId != null)
                        Text(
                          'Track ID: ${state.result!.trackId}',
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontSize: 12,
                          ),
                        ),
                      if (state.result?.message != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            state.result!.message!,
                            style: const TextStyle(fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    ref.read(invoicingControllerProvider.notifier).reset();
                    Navigator.pop(context);
                    onReset();
                  },
                  child: const Text('Emitir Otra Factura'),
                ),
              ] else if (isPending) ...[
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.orange[700],
                  child: const Icon(
                    Icons.schedule,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Factura pendiente de confirmación',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[900],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      if (state.result?.encf != null &&
                          state.result!.encf!.isNotEmpty)
                        Text(
                          'e-NCF: ${state.result!.encf}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      if (state.result?.trackId != null &&
                          state.result!.trackId!.isNotEmpty)
                        Text(
                          'Track ID: ${state.result!.trackId}',
                          style: TextStyle(
                            color: Colors.grey[800],
                            fontSize: 12,
                          ),
                        ),
                      if (state.errorMessage != null &&
                          state.errorMessage!.isNotEmpty) ...[
                        if (state.result?.encf != null ||
                            state.result?.trackId != null)
                          const SizedBox(height: 6),
                        Text(
                          state.errorMessage!,
                          style: TextStyle(
                            color: Colors.orange[900],
                            fontSize: 13,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ] else if (state.result?.message != null &&
                          state.result!.message!.isNotEmpty) ...[
                        if (state.result?.encf != null ||
                            state.result?.trackId != null)
                          const SizedBox(height: 6),
                        Text(
                          state.result!.message!,
                          style: const TextStyle(fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cerrar'),
                    ),
                    ElevatedButton(
                      onPressed: (state.isRateLimited || state.isBusy)
                          ? null
                          : () => ref
                                .read(invoicingControllerProvider.notifier)
                                .refreshStatus(),
                      child: Text(
                        state.isRateLimited
                            ? 'Espere ${state.rateLimitSecondsRemaining}s'
                            : 'Consultar de nuevo',
                      ),
                    ),
                  ],
                ),
              ] else if (isRejected || isError) ...[
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.red,
                  child: Icon(Icons.close, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 16),
                Text(
                  isRejected
                      ? 'Factura Rechazada por la DGII'
                      : 'Error en la Emisión',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.red[800],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.red.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    state.errorMessage ?? state.result?.message ?? 'No se pudo completar la emisión de la factura electrónica.',
                    style: TextStyle(color: Colors.red[900]),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        ref.read(invoicingControllerProvider.notifier).reset();
                        Navigator.pop(context);
                      },
                      child: const Text('Cerrar y Corregir'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _getBusyTitle(InvoiceEmissionStatus status) {
    switch (status) {
      case InvoiceEmissionStatus.capturingLocation:
        return 'Obteniendo Coordenadas GPS...';
      case InvoiceEmissionStatus.sending:
        return 'Enviando Factura a TesteCF...';
      case InvoiceEmissionStatus.polling:
        return 'Consultando Estado en la DGII...';
      default:
        return 'Procesando Emisión...';
    }
  }

  String _getBusySubtitle(InvoiceEmissionStatus status) {
    switch (status) {
      case InvoiceEmissionStatus.capturingLocation:
        return 'Registrando ubicación geográfica para la factura electrónica.';
      case InvoiceEmissionStatus.sending:
        return 'Estableciendo comunicación segura con el servidor de emisión.';
      case InvoiceEmissionStatus.polling:
        return 'Esperando validación de firma y aprobación en el ambiente de pruebas DGII.';
      default:
        return 'Por favor espere un momento.';
    }
  }
}
