import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/clients/data/clients_repository.dart';
import 'package:billify/features/clients/domain/client.dart';
import 'package:billify/features/clients/presentation/client_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lista de clientes con búsqueda, paginación y eliminación.
class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key});

  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Client> _clients = [];
  int _total = 0;
  int _page = 1;
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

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
          .read(clientsRepositoryProvider)
          .list(query: _query);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _clients = result.clients;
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
          .read(clientsRepositoryProvider)
          .list(query: _query, page: nextPage);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _clients = [..._clients, ...result.clients];
        _total = result.total;
        _page = nextPage;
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

  Future<void> _openForm([Client? client]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ClientFormScreen(client: client)),
    );
    if (saved != true || !mounted) return;
    _showMessage('Cliente guardado.');
    await _load();
  }

  Future<void> _confirmDelete(Client client) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text(
          'Se eliminará "${client.name}". Esta acción no se puede deshacer.',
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
      await ref.read(clientsRepositoryProvider).delete(client.id);
      if (!mounted) return;
      _showMessage('Cliente eliminado.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      _showMessage(ApiException.from(error).message);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Clientes')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Nuevo cliente'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Buscar por nombre, RNC o correo',
                  border: const OutlineInputBorder(),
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
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(semanticsLabel: 'Cargando clientes'),
      );
    }

    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _load, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }

    if (_clients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _query.isEmpty
                ? 'Todavía no hay clientes registrados.'
                : 'No hay resultados para "$_query".',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final hasMore = _clients.length < _total;

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        // Deja espacio para que el botón flotante no tape el último cliente.
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: _clients.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index == _clients.length) return _buildLoadMore();

          final client = _clients[index];
          final details = [
            client.rnc ?? '',
            client.phone,
            client.email,
          ].where((value) => value.isNotEmpty).join(' · ');

          return ListTile(
            title: Text(client.name),
            subtitle: details.isEmpty ? null : Text(details),
            onTap: () => _openForm(client),
            trailing: IconButton(
              tooltip: 'Eliminar ${client.name}',
              onPressed: () => _confirmDelete(client),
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
            ? const CircularProgressIndicator(
                semanticsLabel: 'Cargando más clientes',
              )
            : TextButton(
                onPressed: _loadMore,
                child: const Text('Cargar más clientes'),
              ),
      ),
    );
  }
}
