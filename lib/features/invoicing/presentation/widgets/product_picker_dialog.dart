import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/offline_banner.dart';
import 'package:billify/features/products/data/products_repository.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Modal para seleccionar un producto o servicio e ingresar cantidad y descuento.
class ProductPickerDialog extends ConsumerStatefulWidget {
  const ProductPickerDialog({super.key});

  @override
  ConsumerState<ProductPickerDialog> createState() =>
      _ProductPickerDialogState();
}

class _ProductPickerDialogState extends ConsumerState<ProductPickerDialog> {
  final _searchController = TextEditingController();
  final _quantityController = TextEditingController();
  final _discountController = TextEditingController();

  List<Product> _products = [];
  Product? _selectedProduct;
  bool _isLoading = true;
  String? _errorMessage;
  bool _fromCache = false;
  String? _validationError;
  bool _isPercentageDiscount = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _loadProducts(query);
    });
  }

  Future<void> _loadProducts([String query = '']) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _fromCache = false;
    });

    try {
      final repository = ref.read(productsRepositoryProvider);
      final page = await repository.list(query: query, active: true);

      if (!mounted) return;
      setState(() {
        _products = page.products;
        _fromCache = page.fromCache;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = ApiException.from(e).message;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _quantityController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  void _confirmSelection() {
    if (_selectedProduct == null) return;

    setState(() {
      _validationError = null;
    });

    final rawQuantityText = _quantityController.text.trim();
    final rawDiscountText = _discountController.text.trim();

    final rawQuantity = rawQuantityText.isEmpty
        ? '1'
        : rawQuantityText.replaceAll(',', '.');
    final rawDiscount = rawDiscountText.isEmpty
        ? '0'
        : rawDiscountText.replaceAll(',', '.');

    final quantity = double.tryParse(rawQuantity);
    final rawValue = double.tryParse(rawDiscount);

    if (quantity == null || rawValue == null) {
      setState(() {
        _validationError =
            'La cantidad y el descuento deben ser números válidos.';
      });
      return;
    }

    if (quantity <= 0) {
      setState(() {
        _validationError = 'La cantidad debe ser mayor a 0.';
      });
      return;
    }

    double discountInPesos = 0.0;

    if (_isPercentageDiscount) {
      if (rawValue < 0 || rawValue > 100) {
        setState(() {
          _validationError =
              'El porcentaje de descuento debe estar entre 0% y 100%.';
        });
        return;
      }
      final grossTotal = _selectedProduct!.price * quantity;
      discountInPesos = double.parse(
        ((grossTotal) * (rawValue / 100)).toStringAsFixed(2),
      );
    } else {
      final maxDiscount = _selectedProduct!.price * quantity;
      if (rawValue < 0 || rawValue > maxDiscount) {
        setState(() {
          _validationError =
              'El descuento debe estar entre RD\$ 0.00 y RD\$ ${maxDiscount.toStringAsFixed(2)}.';
        });
        return;
      }
      discountInPesos = rawValue;
    }

    Navigator.pop(context, {
      'product': _selectedProduct,
      'quantity': quantity,
      'discount': discountInPesos,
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
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            _debounceTimer?.cancel();
                            _loadProducts('');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onChanged: _onSearchChanged,
              ),
              const SizedBox(height: 12),
              if (_fromCache && _errorMessage == null) ...[
                const OfflineBanner(),
                const SizedBox(height: 12),
              ],

              // Lista de Selección de Producto
              SizedBox(
                height: 200,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _errorMessage != null
                    ? ErrorView(
                        message: _errorMessage!,
                        onRetry: () => _loadProducts(_searchController.text),
                      )
                    : _products.isEmpty
                    ? const Center(child: Text('No hay productos disponibles.'))
                    : ListView.builder(
                        itemCount: _products.length,
                        itemBuilder: (context, index) {
                          final product = _products[index];
                          final isSelected = _selectedProduct?.id == product.id;
                          final hasItbisRate = product.itbisRate != null;

                          return ListTile(
                            enabled: hasItbisRate,
                            selected: isSelected,
                            selectedTileColor: theme
                                .colorScheme
                                .primaryContainer
                                .withValues(alpha: 0.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            title: Text(
                              product.name,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: hasItbisRate
                                    ? null
                                    : theme.disabledColor,
                              ),
                            ),
                            subtitle: Text(
                              hasItbisRate
                                  ? 'Precio: RD\$ ${product.price.toStringAsFixed(2)} | ITBIS: ${product.itbisRate}%'
                                  : 'Sin tasa de ITBIS',
                              style: TextStyle(
                                color: hasItbisRate
                                    ? null
                                    : theme.disabledColor,
                              ),
                            ),
                            trailing: isSelected
                                ? Icon(
                                    Icons.check_circle,
                                    color: theme.colorScheme.primary,
                                  )
                                : null,
                            onTap: hasItbisRate
                                ? () {
                                    setState(() {
                                      _selectedProduct = product;
                                      _validationError = null;
                                    });
                                  }
                                : null,
                          );
                        },
                      ),
              ),
              const SizedBox(height: 16),

              if (_selectedProduct != null) ...[
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _quantityController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Cantidad',
                          hintText: '1',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_validationError != null) {
                            setState(() => _validationError = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _discountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: _isPercentageDiscount
                              ? 'Descuento (%)'
                              : 'Descuento (RD\$)',
                          hintText: '0',
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_validationError != null) {
                            setState(() => _validationError = null);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('Modo: ', style: theme.textTheme.bodySmall),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(value: false, label: Text('RD\$')),
                        ButtonSegment<bool>(value: true, label: Text('%')),
                      ],
                      selected: {_isPercentageDiscount},
                      onSelectionChanged: (Set<bool> newSelection) {
                        setState(() {
                          _isPercentageDiscount = newSelection.first;
                          _validationError = null;
                        });
                      },
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ],

              if (_validationError != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.red.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _validationError!,
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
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
                    onPressed: _selectedProduct != null
                        ? _confirmSelection
                        : null,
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
