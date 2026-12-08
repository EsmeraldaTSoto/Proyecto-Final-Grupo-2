import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/core/widgets/offline_banner.dart';
import 'package:billify/features/products/data/products_repository.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:billify/features/products/presentation/product_form_screen.dart';
import 'package:billify/features/products/presentation/product_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _TypeFilter {
  all(null),
  products(ProductType.product),
  services(ProductType.service);

  const _TypeFilter(this.type);

  final ProductType? type;
}

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Product> _products = [];
  int _total = 0;
  int _page = 1;
  String _query = '';
  _TypeFilter _filter = _TypeFilter.all;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  /// True cuando la lista viene de la caché local.
  bool _offline = false;

  /// Sirve para descartar respuestas de una búsqueda anterior.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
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
          .read(productsRepositoryProvider)
          .list(query: _query, type: _filter.type);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _products = result.products;
        _total = result.total;
        _page = 1;
        _offline = result.fromCache;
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
          .read(productsRepositoryProvider)
          .list(query: _query, type: _filter.type, page: nextPage);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _products = [..._products, ...result.products];
        _total = result.total;
        _page = nextPage;
        _offline = _offline || result.fromCache;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _loadingMore = false);
      _showMessage(ApiException.from(error).message);
    }
  }

  /// Espera a que se deje de escribir para no llamar al API en cada letra.
  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final query = value.trim();
      if (query == _query) return;
      _query = query;
      _load();
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  void _onFilterChanged(Set<_TypeFilter> selection) {
    _filter = selection.first;
    _load();
  }

  Future<void> _openForm([Product? product]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ProductFormScreen(product: product)),
    );
    if (saved != true || !mounted) return;
    _showMessage('Guardado.');
    await _load();
  }

  Future<void> _confirmDelete(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Eliminar ${productTypeLabel(product.type).toLowerCase()}'),
        content: Text(
          'Se eliminará "${product.name}". Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(productsRepositoryProvider).delete(product.id);
      if (!mounted) return;
      _showMessage('Eliminado.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      _showMessage(ApiException.from(error).message);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Productos y servicios')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Buscar por nombre, código o descripción',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<_TypeFilter>(
                segments: const [
                  ButtonSegment(value: _TypeFilter.all, label: Text('Todos')),
                  ButtonSegment(
                    value: _TypeFilter.products,
                    label: Text('Productos'),
                  ),
                  ButtonSegment(
                    value: _TypeFilter.services,
                    label: Text('Servicios'),
                  ),
                ],
                selected: {_filter},
                onSelectionChanged: _onFilterChanged,
              ),
            ),
            const SizedBox(height: 8),
            if (_offline && _error == null) const OfflineBanner(),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) return const LoadingView();

    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    if (_products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _query.isEmpty
                ? 'No hay registros todavía.'
                : 'No hay resultados para "$_query".',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final hasMore = _products.length < _total;

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        // Deja espacio para que el botón flotante no tape el último elemento.
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: _products.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index == _products.length) return _buildLoadMore();

          final product = _products[index];
          final details = [
            productTypeLabel(product.type),
            product.code ?? '',
            product.category,
            if (!product.active) 'Inactivo',
          ].where((value) => value.isNotEmpty).join(' · ');

          final rate = product.itbisRate;
          final itbis = rate == null ? '(ITBIS sin dato)' : '+ ITBIS $rate%';

          return ListTile(
            title: Text(product.name),
            subtitle: Text('${formatPrice(product.price)} $itbis\n$details'),
            isThreeLine: true,
            onTap: () => _openForm(product),
            trailing: IconButton(
              tooltip: 'Eliminar ${product.name}',
              onPressed: () => _confirmDelete(product),
              icon: const Icon(Icons.delete_outline),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoadMore() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: _loadingMore
            ? const CircularProgressIndicator(semanticsLabel: 'Cargando más')
            : TextButton(onPressed: _loadMore, child: const Text('Cargar más')),
      ),
    );
  }
}
