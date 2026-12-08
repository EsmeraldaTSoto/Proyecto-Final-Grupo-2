// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/utils/formatters.dart';
import 'package:billify/features/qr_verification/domain/qr_verification_result.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Muestra el resultado de autenticidad y los datos de la factura escaneada.
class QrVerificationResultScreen extends StatelessWidget {
  const QrVerificationResultScreen({required this.result, super.key});

  final QrVerificationResult result;

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No se pudo abrir el enlace en el navegador.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invoice = result.invoice;
    final payload = result.payload;
    final officialUrl = result.officialExternalUrl;

    return Scaffold(
      appBar: AppBar(title: const Text('Resultado de verificación')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStatusCard(context),
              const SizedBox(height: 16),
              if (invoice != null) ...[
                _buildInvoiceSection(context, invoice),
                const SizedBox(height: 16),
              ],
              _buildPayloadSection(context, payload),
              if (officialUrl != null) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => _openUrl(context, officialUrl),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Verificar en portal oficial'),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear otro comprobante'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final IconData icon;
    final String title;
    final String subtitle;
    final Color background;
    final Color foreground;

    if (result.hasDataMismatch) {
      icon = Icons.gpp_bad_outlined;
      title = 'Los datos no coinciden';
      subtitle =
          'El monto total o el código de seguridad del QR no coincide con la factura registrada en el sistema.';
      background = scheme.errorContainer;
      foreground = scheme.onErrorContainer;
    } else if (result.isValid) {
      icon = Icons.verified_outlined;
      title = 'Comprobante verificado en el sistema';
      subtitle =
          'El código y los datos coinciden con una factura electrónica registrada.';
      background = scheme.primaryContainer;
      foreground = scheme.onPrimaryContainer;
    } else if (result.payload.isDgiiUrl) {
      icon = Icons.info_outline;
      title = 'Enlace externo de la DGII detectado';
      subtitle =
          'El comprobante no está registrado en esta cuenta. Ábrelo en el portal oficial para validar su estado ante la DGII.';
      background = scheme.tertiaryContainer;
      foreground = scheme.onTertiaryContainer;
    } else {
      icon = Icons.warning_amber_rounded;
      title = 'Comprobante no encontrado';
      subtitle =
          'El código leído no coincide con ninguna factura registrada en esta cuenta.';
      background = scheme.errorContainer;
      foreground = scheme.onErrorContainer;
    }

    return Card(
      color: background,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, size: 40, color: foreground),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleMedium?.copyWith(color: foreground),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: textTheme.bodyMedium?.copyWith(color: foreground),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceSection(BuildContext context, VerifiedInvoice invoice) {
    final textTheme = Theme.of(context).textTheme;
    final date = invoice.issuedAt;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Datos de la factura', style: textTheme.titleMedium),
            const Divider(height: 20),
            if (invoice.encf.isNotEmpty) _row('e-NCF', invoice.encf),
            if (invoice.type.isNotEmpty) _row('Tipo', invoice.type),
            _row('Estado', invoice.status),
            if (invoice.clientName.isNotEmpty)
              _row('Cliente', invoice.clientName),
            if (invoice.clientRnc.isNotEmpty)
              _row('RNC / Cédula', invoice.clientRnc),
            if (date != null)
              _row(
                'Fecha',
                MaterialLocalizations.of(context).formatMediumDate(date),
              ),
            _row('Monto total', formatMoney(invoice.total)),
            if (invoice.securityCode.isNotEmpty)
              _row('Código de seguridad', invoice.securityCode),
          ],
        ),
      ),
    );
  }

  Widget _buildPayloadSection(BuildContext context, QrPayloadInfo payload) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Contenido leído del QR', style: textTheme.titleMedium),
            const Divider(height: 20),
            if (payload.encf != null) _row('e-NCF QR', payload.encf!),
            if (payload.issuerRnc != null)
              _row('RNC Emisor', payload.issuerRnc!),
            if (payload.buyerRnc != null)
              _row('RNC Comprador', payload.buyerRnc!),
            if (payload.totalAmount != null)
              _row('Monto QR', formatMoney(payload.totalAmount!)),
            if (payload.securityCode != null)
              _row('Código seguridad', payload.securityCode!),
            if (payload.issueDate != null)
              _row('Fecha QR', payload.issueDate!),
            const SizedBox(height: 8),
            Text('Cadena original:', style: textTheme.labelMedium),
            const SizedBox(height: 4),
            SelectableText(payload.raw, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 135,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
