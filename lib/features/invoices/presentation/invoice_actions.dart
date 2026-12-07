// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/formatters.dart';
import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Guarda el link público de cada factura mientras no venza, para no crear
/// uno nuevo cada vez que se abre o comparte el mismo PDF.
class InvoiceLinkCache {
  InvoiceLinkCache(this._repository);

  final InvoicesRepository _repository;
  final Map<String, InvoiceShareLink> _links = {};

  Future<InvoiceShareLink> linkFor(String invoiceId) async {
    final cached = _links[invoiceId];
    if (cached != null && cached.isValid) return cached;
    final link = await _repository.createShareLink(invoiceId);
    _links[invoiceId] = link;
    return link;
  }
}

final invoiceLinkCacheProvider = Provider<InvoiceLinkCache>(
      (ref) => InvoiceLinkCache(ref.watch(invoicesRepositoryProvider)),
);

/// Abre el PDF de la factura en el visor del teléfono.
///
/// GET /facturas/{id}/pdf exige el token en el header y el visor externo no
/// lo puede enviar, así que se abre el link público de /compartir.
Future<void> openInvoicePdf(
    BuildContext context,
    WidgetRef ref,
    Invoice invoice,
    ) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final link = await ref.read(invoiceLinkCacheProvider).linkFor(invoice.id);
    final opened = await launchExternal(link.url);
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el PDF.')),
      );
    }
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(ApiException.from(error).message)),
    );
  }
}

/// Crea el link del PDF y muestra las opciones para compartirlo.
Future<void> shareInvoice(
    BuildContext context,
    WidgetRef ref,
    Invoice invoice,
    ) async {
  final messenger = ScaffoldMessenger.of(context);
  final InvoiceShareLink link;
  try {
    link = await ref.read(invoiceLinkCacheProvider).linkFor(invoice.id);
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(ApiException.from(error).message)),
    );
    return;
  }
  if (!context.mounted) return;

  final text = shareText(invoice, link.url);

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      void close() => Navigator.of(sheetContext).pop();

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Compartir factura ${invoice.ncf}',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            if (link.whatsappUrl != null)
              ListTile(
                leading: const Icon(Icons.chat_outlined),
                title: const Text('WhatsApp'),
                onTap: () async {
                  close();
                  if (!await launchExternal(link.whatsappUrl!)) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('No se pudo abrir WhatsApp.'),
                      ),
                    );
                  }
                },
              ),
            if (link.mailtoUrl != null)
              ListTile(
                leading: const Icon(Icons.email_outlined),
                title: const Text('Correo'),
                onTap: () async {
                  close();
                  if (!await launchExternal(link.mailtoUrl!)) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('No se encontró una app de correo.'),
                      ),
                    );
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Otras apps'),
              onTap: () {
                close();
                SharePlus.instance.share(
                  ShareParams(text: text, subject: 'Factura ${invoice.ncf}'),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('Copiar enlace'),
              subtitle: link.expiresAt == null
                  ? null
                  : Text(
                'Vence el '
                    '${MaterialLocalizations.of(sheetContext).formatMediumDate(link.expiresAt!.toLocal())}',
              ),
              onTap: () async {
                close();
                await Clipboard.setData(ClipboardData(text: link.url));
                messenger.showSnackBar(
                  const SnackBar(content: Text('Enlace copiado.')),
                );
              },
            ),
          ],
        ),
      );
    },
  );
}

/// Mensaje que se envía al compartir.
String shareText(Invoice invoice, String url) =>
    'Factura ${invoice.ncf} por ${formatMoney(invoice.total)}.\n'
        'Ver PDF: $url';

/// Abre un enlace fuera de la app (navegador, visor de PDF, WhatsApp…).
Future<bool> launchExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}