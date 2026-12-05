import 'package:billify/features/clients/data/clients_repository.dart';
import 'package:billify/features/clients/domain/client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Widget para seleccionar y mostrar el cliente en la factura.
class ClientSelectorTile extends ConsumerWidget {
  const ClientSelectorTile({
    super.key,
    required this.selectedClient,
    required this.isRequired,
    required this.onClientSelected,
    this.onClientCleared,
  });

  final Client? selectedClient;
  final bool isRequired;
  final ValueChanged<Client> onClientSelected;
  final VoidCallback? onClientCleared;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final hasClient = selectedClient != null;
    final hasValidRnc = selectedClient?.hasValidRnc ?? false;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isRequired && (!hasClient || !hasValidRnc)
              ? theme.colorScheme.error.withOpacity(0.6)
              : theme.colorScheme.outlineVariant,
          width: isRequired && (!hasClient || !hasValidRnc) ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: hasClient
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            hasClient ? Icons.person : Icons.person_add_outlined,
            color: hasClient
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
        title: Text(
          hasClient ? selectedClient!.name : 'Seleccionar Cliente',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasClient) ...[
                Text(
                  selectedClient!.rnc != null && selectedClient!.rnc!.isNotEmpty
                      ? 'RNC/Cédula: ${selectedClient!.rnc}'
                      : 'Sin RNC registrado',
                  style: theme.textTheme.bodyMedium,
                ),
                if (selectedClient!.email.isNotEmpty)
                  Text(
                    selectedClient!.email,
                    style: theme.textTheme.bodySmall,
                  ),
              ] else ...[
                Text(
                  isRequired
                      ? 'Obligatorio para e-CF Tipo 31 (Crédito Fiscal)'
                      : 'Opcional para e-CF Tipo 32 (Consumo)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isRequired ? theme.colorScheme.error : null,
                  ),
                ),
              ],
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasClient && onClientCleared != null)
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: onClientCleared,
                tooltip: 'Remover cliente',
              ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _openClientPicker(context, ref),
            ),
          ],
        ),
        onTap: () => _openClientPicker(context, ref),
      ),
    );
  }

  Future<void> _openClientPicker(BuildContext context, WidgetRef ref) async {
    final client = await showModalBottomSheet<Client>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _ClientPickerModal(ref: ref),
    );

    if (client != null) {
      onClientSelected(client);
    }
  }
}

class _ClientPickerModal extends StatefulWidget {
  const _ClientPickerModal({required this.ref});

  final WidgetRef ref;

  @override
  State<_ClientPickerModal> createState() => _ClientPickerModalState();
}

class _ClientPickerModalState extends State<_ClientPickerModal> {
  final _searchController = TextEditingController();
  List<Client> _clients = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Datos de prueba (fallback si el API falla o está vacía)
  final List<Client> _mockClients = const [
    Client(
      id: '1',
      name: 'Empresa Comercial SRL',
      rnc: '130123456',
      email: 'contacto@comercial.com.do',
      phone: '8095551234',
    ),
    Client(
      id: '2',
      name: 'Juan Pérez Consumer',
      rnc: '00112345678',
      email: 'juan.perez@gmail.com',
      phone: '8295554321',
    ),
    Client(
      id: '3',
      name: 'Distribuidora del Caribe CXA',
      rnc: '101987654',
      email: 'ventas@distribuidoracaribe.com',
      phone: '8092223344',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  Future<void> _loadClients([String query = '']) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repository = widget.ref.read(clientsRepositoryProvider);
      final page = await repository.list(query: query);

      if (page.clients.isNotEmpty) {
        setState(() {
          _clients = page.clients;
          _isLoading = false;
        });
      } else {
        // Fallback a clientes de prueba si la lista en la API está vacía
        _applyMockFallback(query);
      }
    } catch (_) {
      // Si la API falla, usamos datos de prueba para no bloquear el desarrollo de emisión
      _applyMockFallback(query);
    }
  }

  void _applyMockFallback(String query) {
    final filtered = query.isEmpty
        ? _mockClients
        : _mockClients.where((c) =>
            c.name.toLowerCase().contains(query.toLowerCase()) ||
            (c.rnc != null && c.rnc!.contains(query))).toList();

    setState(() {
      _clients = filtered;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    return Padding(
      padding: EdgeInsets.only(
        bottom: mediaQuery.viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: SizedBox(
        height: mediaQuery.size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Seleccionar Cliente',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o RNC...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _loadClients('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (val) => _loadClients(val),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _clients.isEmpty
                      ? const Center(
                          child: Text('No se encontraron clientes.'),
                        )
                      : ListView.separated(
                          itemCount: _clients.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final client = _clients[index];
                            final isValidRnc = client.hasValidRnc;

                            return ListTile(
                              leading: CircleAvatar(
                                child: Text(
                                  client.name.isNotEmpty
                                      ? client.name[0].toUpperCase()
                                      : 'C',
                                ),
                              ),
                              title: Text(
                                client.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                client.rnc != null && client.rnc!.isNotEmpty
                                    ? 'RNC: ${client.rnc}'
                                    : 'Sin RNC registrado',
                              ),
                              trailing: isValidRnc
                                  ? const Chip(
                                      label: Text('RNC Válido'),
                                      backgroundColor: Colors.green,
                                      labelStyle: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                      ),
                                    )
                                  : null,
                              onTap: () => Navigator.pop(context, client),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
