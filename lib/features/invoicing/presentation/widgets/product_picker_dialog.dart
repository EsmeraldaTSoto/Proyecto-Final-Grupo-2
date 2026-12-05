import 'package:billify/features/products/data/products_repository.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Modal para seleccionar un producto o servicio e ingresar cantidad y descuento.
class ProductPickerDialog extends ConsumerStatefulWidget {
  const ProductPickerDialog({super.key});

  @override
  ConsumerState<ProductPickerDialog> createState() => _ProductPickerDialogState();
}

class _ProductPickerDialogState extends ConsumerState<ProductPickerDialog> {
  final _searchController = TextEditingController();
  final _quantityController = TextEditingController(text: '1.0');
  final _discountController = TextEditingController(text: '0.0');

  List<Product> _products = [];
  Product? _selectedProduct;
  bool _isLoading = true;

  // Datos de prueba (fallback si el API de productos no devuelve ítems o falla)
  final List<Product> _mockProducts = const [
    Product(
      id: '1',
      name: 'Laptop Dell Inspiron 15',
      price: 35000.0,
      code: 'PROD-001',
      itbisRate: 18,
      category: 'Tecnología',
      type: ProductType.product,
    ),
    Product(
      id: '2',
      name: 'Servicio de Soporte Técnico',
      price: 2500.0,
      code: 'SERV-001',
      itbisRate: 18,
      category: 'Servicios',
      type: ProductType.service,
    ),
    Product(
      id: '3',
      name: 'Resma de Papel Bond 8.5x11',
      price: 350.0,
      code: 'OFF-002',
      itbisRate: 18,
      category: 'Oficina',
      type: ProductType.product,
    ),
    Product(
      id: '4',
      name: 'Pan Integral (Exento ITBIS)',
      price: 120.0,
      code: 'ALIM-003',
      itbisRate: 0,
      category: 'Alimentos',
      type: ProductType.product,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts([String query = '']) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final repository = ref.read(productsRepositoryProvider);
      final page = await repository.list(query: query, active: true);

      if (page.products.isNotEmpty) {
        setState(() {
          _products = page.products;
          _isLoading = false;
        });
      } else {
        _applyMockFallback(query);
      }
    } catch (_) {
      _applyMockFallback(query);
    }
  }

  void _applyMockFallback(String query) {
    final filtered = query.isEmpty
        ? _mockProducts
        : _mockProducts
            .where((p) =>
                p.name.toLowerCase().contains(query.toLowerCase()) ||
                (p.code != null && p.code!.toLowerCase().contains(query.toLowerCase())))
            .toList();

    setState(() {
      _products = filtered;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _quantityController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  void _confirmSelection() {
    if (_selectedProduct == null) return;

    final quantity = double.tryParse(_quantityController.text) ?? 1.0;
    final discount = double.tryParse(_discountController.text) ?? 0.0;

    if (quantity <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La cantidad debe ser mayor a 0')),
      );
      return;
    }

    Navigator.pop(context, {
      'product': _selectedProduct,
      'quantity': quantity,
      'discount': discount,
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Agregar Producto a la Factura',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              // Campo de Búsqueda
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Buscar producto por nombre o código...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onChanged: (val) => _loadProducts(val),
              ),
              const SizedBox(height: 12),
              // Lista de Selección de Producto
              SizedBox(
                height: 180,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _products.isEmpty
                        ? const Center(child: Text('No hay productos disponibles.'))
                        : ListView.builder(
                            itemCount: _products.length,
                            itemBuilder: (context, index) {
                              final product = _products[index];
                              final isSelected = _selectedProduct?.id == product.id;
                              final itbisRate = product.itbisRate ?? 18;

                              return ListTile(
                                selected: isSelected,
                                selectedTileColor:
                                    theme.colorScheme.primaryContainer.withOpacity(0.5),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                title: Text(
                                  product.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  'Precio: RD\$ ${product.price.toStringAsFixed(2)} | ITBIS: $itbisRate%',
                                ),
                                trailing: isSelected
                                    ? Icon(
                                        Icons.check_circle,
                                        color: theme.colorScheme.primary,
                                      )
                                    : null,
                                onTap: () {
                                  setState(() {
                                    _selectedProduct = product;
                                  });
                                },
                              );
                            },
                          ),
              ),
              const SizedBox(height: 16),
              if (_selectedProduct != null) ...[
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _quantityController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Cantidad',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _discountController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Descuento (RD\$)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _selectedProduct != null ? _confirmSelection : null,
                    child: const Text('Agregar Item'),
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
