import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/form_values.dart';
import 'package:billify/core/utils/validators.dart';
import 'package:billify/features/products/data/products_repository.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:billify/features/products/domain/unit_of_measure.dart';
import 'package:billify/features/products/presentation/product_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Formulario para crear o editar un producto o servicio. Al guardar
/// devuelve true.
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.product});

  /// Si es null se crea uno nuevo.
  final Product? product;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  /// Números con punto decimal. La coma se rechaza para que "1,5" no se
  /// guarde por error como 15.
  static final RegExp _pricePattern = RegExp(r'^\d+(\.\d{1,4})?$');

  final _formKey = GlobalKey<FormState>();

  late final _name = TextEditingController(text: widget.product?.name);
  late final _price = TextEditingController(text: _initialPrice());
  late final _code = TextEditingController(text: widget.product?.code);
  late final _category = TextEditingController(text: widget.product?.category);
  late final _description = TextEditingController(
    text: widget.product?.description,
  );

  late ProductType _type = widget.product?.type ?? ProductType.product;

  /// Un producto nuevo empieza en 18. Al editar uno sin tasa queda vacía para
  /// que se elija, en lugar de asumirla.
  late int? _itbisRate = widget.product == null
      ? 18
      : widget.product!.itbisRate;
  late int _unitCode = widget.product?.unitCode ?? 47;
  late bool _active = widget.product?.active ?? true;

  List<UnitOfMeasure> _units = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadUnits();
  }

  @override
  void dispose() {
    for (final controller in [_name, _price, _code, _category, _description]) {
      controller.dispose();
    }
    super.dispose();
  }

  String _initialPrice() {
    final price = widget.product?.price;
    if (price == null) return '';
    return price == price.roundToDouble()
        ? price.toStringAsFixed(0)
        : price.toString();
  }

  Future<void> _loadUnits() async {
    try {
      final units = await ref.read(productsRepositoryProvider).units();
      if (!mounted) return;
      setState(() => _units = units);
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'No se cargaron las unidades de medida. '
        '${ApiException.from(error).message}',
      );
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final product = widget.product;

    final input = ProductInput(
      name: _name.text,
      price: double.parse(_price.text.trim()),
      code: optionalText(_code.text, product?.code),
      description: optionalText(_description.text, product?.description),
      category: optionalText(_category.text, product?.category),
      itbisRate: _itbisRate!,
      unitCode: _unitCode,
      type: _type,
      active: _active,
    );

    setState(() => _saving = true);
    try {
      final repository = ref.read(productsRepositoryProvider);
      if (product == null) {
        await repository.create(input);
      } else {
        await repository.update(product.id, input);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(ApiException.from(error).message);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validatePrice(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'El precio es obligatorio.';
    if (!_pricePattern.hasMatch(text)) {
      return 'Escribe solo números, con punto para los decimales.';
    }
    if (double.parse(text) <= 0) return 'El precio debe ser mayor que cero.';
    return null;
  }

  /// Opciones de unidad, incluyendo siempre la que está seleccionada para que
  /// el campo funcione aunque el catálogo no haya llegado.
  Map<int, String> _unitOptions() {
    final options = {for (final unit in _units) unit.code: unit.name};
    final current = widget.product?.unitName ?? '';
    options.putIfAbsent(
      _unitCode,
      () => current.isNotEmpty
          ? current
          : (_unitCode == 47 ? 'Unidad' : 'Código $_unitCode'),
    );
    return options;
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final isNew = widget.product == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${isNew ? 'Nuevo' : 'Editar'} ${productTypeLabel(_type).toLowerCase()}',
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<ProductType>(
                  segments: const [
                    ButtonSegment(
                      value: ProductType.product,
                      label: Text('Producto'),
                      icon: Icon(Icons.inventory_2_outlined),
                    ),
                    ButtonSegment(
                      value: ProductType.service,
                      label: Text('Servicio'),
                      icon: Icon(Icons.handyman_outlined),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (selection) =>
                      setState(() => _type = selection.first),
                ),
                gap,
                TextFormField(
                  controller: _name,
                  maxLength: ProductInput.maxNameLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (value) {
                    const max = ProductInput.maxNameLength;
                    if ((value?.trim().length ?? 0) > max) {
                      return 'Máximo $max caracteres.';
                    }
                    return Validators.notEmpty(
                      value,
                      'El nombre es obligatorio.',
                    );
                  },
                ),
                gap,
                TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Precio sin ITBIS',
                    prefixText: 'RD\$ ',
                  ),
                  validator: _validatePrice,
                ),
                gap,
                DropdownButtonFormField<int>(
                  initialValue: _itbisRate,
                  decoration: const InputDecoration(labelText: 'Tasa de ITBIS'),
                  items: [
                    for (final rate in {18, 16, 0, ?_itbisRate})
                      DropdownMenuItem(value: rate, child: Text('$rate%')),
                  ],
                  onChanged: (value) => _itbisRate = value ?? _itbisRate,
                  validator: (value) =>
                      value == null ? 'Elige la tasa de ITBIS.' : null,
                ),
                gap,
                DropdownButtonFormField<int>(
                  initialValue: _unitCode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Unidad de medida',
                  ),
                  items: [
                    for (final option in _unitOptions().entries)
                      DropdownMenuItem(
                        value: option.key,
                        child: Text(option.value),
                      ),
                  ],
                  onChanged: (value) => _unitCode = value ?? _unitCode,
                ),
                gap,
                TextFormField(
                  controller: _code,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Código (opcional)',
                  ),
                ),
                gap,
                TextFormField(
                  controller: _category,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Categoría (opcional)',
                  ),
                ),
                gap,
                TextFormField(
                  controller: _description,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Descripción (opcional)',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activo'),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
                gap,
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Guardando…' : 'Guardar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
