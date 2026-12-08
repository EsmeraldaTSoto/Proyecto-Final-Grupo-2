// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/formatters.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/invoices/data/invoices_repository.dart';
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:billify/features/invoices/invoices_routes.dart';
import 'package:billify/features/invoices/presentation/widgets/invoice_status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Pestaña "Facturas": lista paginada de las facturas del usuario.
class InvoicesScreen extends ConsumerStatefulWidget {
  const InvoicesScreen({super.key});

  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends ConsumerState<InvoicesScreen> {
  /// Filtros por tipo de e-CF. Null = todas.
  static const List<(String?, String)> _filters = [
    (null, 'Todas'),
    ('31', 'Crédito fiscal'),
    ('32', 'Consumo'),
    ('34', 'Notas de crédito'),
    ('33', 'Notas de débito'),
  ];

  List<Invoice> _invoices = [];
  int _total = 0;
  int _page = 1;
  String? _type;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  /// Sirve para descartar respuestas de una carga anterior.
  int _requestId = 0;

  /// La pestaña vive en un IndexedStack y no se reconstruye al volver a
  /// ella, así que se escucha el router para recargar al regresar (por
  /// ejemplo, después de emitir una factura en la pestaña "Emitir").
  GoRouter? _router;
  String _lastPath = InvoiceRoutes.list;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (identical(router, _router)) return;
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _router = router;
    router?.routerDelegate.addListener(_onRouteChanged);
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  void _onRouteChanged() {
    final router = _router;
    if (router == null) return;
    final path = router.routerDelegate.currentConfiguration.uri.path;
    // Solo al llegar desde otra pestaña; del detalle o del mapa no hace
    // falta (el detalle ya actualiza su factura al volver).
    final cameFromOutside = !_lastPath.startsWith(InvoiceRoutes.list);
    _lastPath = path;
    if (path != InvoiceRoutes.list || !cameFromOutside) return;
    // El router avisa en medio de la navegación: se recarga después del
    // cuadro actual para no llamar a setState durante el build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_loading) _load(showSpinner: false);
    });
  }

  Future<void> _load({bool showSpinner = true}) async {
    final requestId = ++_requestId;
    setState(() {
      _loading = showSpinner;
      _loadingMore = false;
      _error = null;
    });

    try {
      final result = await ref
          .read(invoicesRepositoryProvider)
          .list(type: _type);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _invoices = result.invoices;
        _total = result.total;
        _page = 1;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final requestId = _requestId;
    setState(() => _loadingMore = true);

    try {
      final nextPage = _page + 1;
      final result = await ref
          .read(invoicesRepositoryProvider)
          .list(page: nextPage, type: _type);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        // Evita repetir facturas si llegó una nueva mientras se paginaba.
        final known = {for (final invoice in _invoices) invoice.id};
        _invoices = [
          ..._invoices,
          for (final invoice in result.invoices)
            if (!known.contains(invoice.id)) invoice,
        ];
        _total = result.total;
        _page = nextPage;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ApiException.from(error).message)));
    }
  }

  void _selectType(String? type) {
    if (type == _type) return;
    _type = type;
    _load();
  }

  Future<void> _openDetail(Invoice invoice) async {
    await context.push<void>(InvoiceRoutes.detail(invoice.id));
    // Si seguía "En proceso", el detalle pudo actualizar el estado.
    if (!mounted || invoice.status.isFinal) return;
    try {
      final updated = await ref
          .read(invoicesRepositoryProvider)
          .detail(invoice.id);
      if (!mounted) return;
      setState(() {
        _invoices = [
          for (final item in _invoices) item.id == updated.id ? updated : item,
        ];
      });
    } catch (_) {
      // La lista se queda como estaba; se actualiza al refrescar.
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Mis facturas'),
      actions: [
        IconButton(
          tooltip: 'Ver en el mapa',
          icon: const Icon(Icons.map_outlined),
          onPressed: () => context.push<void>(InvoiceRoutes.map),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          _buildFilters(),
          Expanded(child: _buildContent()),
        ],
      ),
    ),
  );

  Widget _buildFilters() => SizedBox(
    height: 56,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: _filters.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, index) {
        final (type, label) = _filters[index];
        return ChoiceChip(
          label: Text(label),
          selected: _type == type,
          onSelected: _loading ? null : (_) => _selectType(type),
        );
      },
    ),
  );

  Widget _buildContent() {
    if (_loading) return const LoadingView(message: 'Cargando facturas…');

    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    if (_invoices.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(showSpinner: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              _type == null
                  ? 'Todavía no has emitido facturas.'
                  : 'No hay facturas de este tipo.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final hasMore = _invoices.length < _total;

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: _invoices.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _invoices.length) return _buildLoadMore();
          return InvoiceTile(
            invoice: _invoices[index],
            onTap: () => _openDetail(_invoices[index]),
          );
        },
      ),
    );
  }

  Widget _buildLoadMore() => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: _loadingMore
          ? const CircularProgressIndicator(semanticsLabel: 'Cargando más')
          : TextButton(
        onPressed: _loadMore,
        child: Text(
          'Cargar más facturas (${_invoices.length} de $_total)',
        ),
      ),
    ),
  );
}

/// Tarjeta de una factura en la lista.
class InvoiceTile extends StatelessWidget {
  const InvoiceTile({required this.invoice, this.onTap, super.key});

  final Invoice invoice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final date = invoice.date;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                      style: textTheme.titleMedium,
                    ),
                  ),
                  InvoiceStatusChip(invoice: invoice),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                invoice.receiverLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    [
                      invoice.typeLabel,
                      if (date != null)
                        MaterialLocalizations.of(context).formatMediumDate(date),
                    ].join(' · '),
                    style: textTheme.bodySmall,
                  ),
                  const Spacer(),
                  Text(
                    formatMoney(invoice.total),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}