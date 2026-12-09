import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/formatters.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/drafts/data/drafts_repository.dart';
import 'package:billify/features/drafts/domain/saved_draft.dart';
import 'package:billify/features/invoices/presentation/pdf_viewer_screen.dart';
import 'package:billify/features/invoicing/invoicing_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

/// Borradores guardados: retomar, imprimir como proforma o eliminar.
class DraftsScreen extends ConsumerStatefulWidget {
  const DraftsScreen({super.key});

  @override
  ConsumerState<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends ConsumerState<DraftsScreen> {
  List<SavedDraft>? _drafts;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final drafts = await ref.read(draftsRepositoryProvider).list();
      if (!mounted) return;
      setState(() => _drafts = drafts);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiException.from(error).message);
    }
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _resume(SavedDraft draft) async {
    await context.push(InvoicingRoutes.emit, extra: draft);
    if (mounted) _load();
  }

  /// Abre la proforma en el visor; desde ahí se comparte o imprime.
  Future<void> _openProforma(SavedDraft draft) async {
    setState(() => _busyId = draft.id);
    try {
      final bytes = await ref
          .read(draftsRepositoryProvider)
          .proformaPdf(draft.id);
      if (!mounted) return;
      setState(() => _busyId = null);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerScreen(
            title: 'Proforma',
            bytes: bytes,
            onShare: () => SharePlus.instance.share(
              ShareParams(
                files: [
                  XFile.fromData(
                    bytes,
                    mimeType: 'application/pdf',
                    name: 'proforma.pdf',
                  ),
                ],
                fileNameOverrides: ['proforma.pdf'],
                subject: 'Proforma ${_title(draft)}',
              ),
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) _showMessage(ApiException.from(error).message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _delete(SavedDraft draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar borrador'),
        content: Text('¿Eliminar "${_title(draft)}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyId = draft.id);
    try {
      await ref.read(draftsRepositoryProvider).delete(draft.id);
      if (!mounted) return;
      _showMessage('Borrador eliminado.');
      await _load();
    } catch (error) {
      if (mounted) _showMessage(ApiException.from(error).message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  String _title(SavedDraft draft) =>
      draft.name.isEmpty ? 'Borrador sin nombre' : draft.name;

  @override
  Widget build(BuildContext context) {
    final drafts = _drafts;
    return Scaffold(
      appBar: AppBar(title: const Text('Borradores')),
      body: _error != null
          ? ErrorView(message: _error!, onRetry: _load)
          : drafts == null
          ? const LoadingView(message: 'Cargando borradores…')
          : RefreshIndicator(
              onRefresh: _load,
              child: drafts.isEmpty
                  ? ListView(
                      children: const [
                        Padding(
                          padding: EdgeInsets.all(32),
                          child: Text(
                            'No tienes borradores. Guarda uno desde Nueva factura.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      itemCount: drafts.length,
                      itemBuilder: (context, index) =>
                          _buildTile(drafts[index]),
                    ),
            ),
    );
  }

  Widget _buildTile(SavedDraft draft) {
    final date = draft.updatedAt;
    final details = [
      if (draft.total != null) formatMoney(draft.total!),
      '${draft.items.length} ${draft.items.length == 1 ? 'item' : 'items'}',
      if (!draft.complete)
        draft.calculationError?.isNotEmpty == true
            ? 'Incompleto: ${draft.calculationError}'
            : 'Incompleto',
      if (date != null)
        MaterialLocalizations.of(context).formatShortDate(date.toLocal()),
    ];
    final busy = _busyId == draft.id;

    return ListTile(
      leading: const Icon(Icons.edit_note_outlined),
      title: Text(_title(draft)),
      subtitle: Text(details.join(' · ')),
      onTap: busy ? null : () => _resume(draft),
      trailing: busy
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : PopupMenuButton<String>(
              onSelected: (action) =>
                  action == 'pdf' ? _openProforma(draft) : _delete(draft),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'pdf',
                  child: ListTile(
                    leading: Icon(Icons.picture_as_pdf_outlined),
                    title: Text('Proforma (PDF)'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete_outline),
                    title: Text('Eliminar'),
                  ),
                ),
              ],
            ),
    );
  }
}
