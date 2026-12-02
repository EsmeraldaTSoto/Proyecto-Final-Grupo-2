import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/clients/data/clients_repository.dart';
import 'package:billify/features/clients/domain/client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Formulario para crear o editar un cliente. Al guardar devuelve true.
class ClientFormScreen extends ConsumerStatefulWidget {
  const ClientFormScreen({super.key, this.client});

  /// Si es null se crea un cliente nuevo.
  final Client? client;

  @override
  ConsumerState<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends ConsumerState<ClientFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final _rnc = TextEditingController(text: widget.client?.rnc);
  late final _name = TextEditingController(text: widget.client?.name);
  late final _tradeName = TextEditingController(text: widget.client?.tradeName);
  late final _phone = TextEditingController(text: widget.client?.phone);
  late final _email = TextEditingController(text: widget.client?.email);
  late final _address = TextEditingController(text: widget.client?.address);
  late final _notes = TextEditingController(text: widget.client?.notes);

  bool _saving = false;
  bool _searchingRnc = false;

  @override
  void dispose() {
    for (final controller in [
      _rnc,
      _name,
      _tradeName,
      _phone,
      _email,
      _address,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _lookupRnc() async {
    if (!Client.isValidRnc(_rnc.text)) {
      _showMessage('El RNC tiene 9 dígitos y la cédula tiene 11.');
      return;
    }

    setState(() => _searchingRnc = true);
    try {
      final info = await ref
          .read(clientsRepositoryProvider)
          .lookupRnc(_rnc.text);
      if (!mounted) return;
      _name.text = info.name;
      if (info.tradeName.isNotEmpty) _tradeName.text = info.tradeName;
      _showMessage('${info.name}. Estado en la DGII: ${info.status}');
    } catch (error) {
      if (!mounted) return;
      _showMessage(ApiException.from(error).message);
    } finally {
      if (mounted) setState(() => _searchingRnc = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final input = ClientInput(
      name: _name.text,
      rnc: _rnc.text.trim(),
      tradeName: _tradeName.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      address: _address.text.trim(),
      notes: _notes.text.trim(),
    );

    setState(() => _saving = true);
    try {
      final repository = ref.read(clientsRepositoryProvider);
      final client = widget.client;
      if (client == null) {
        await repository.create(input);
      } else {
        await repository.update(client.id, input);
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validateRnc(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || Client.isValidRnc(text)) return null;
    return 'Escribe 9 dígitos (RNC) u 11 (cédula).';
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'El nombre es obligatorio.';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
      return null;
    }
    return 'Revisa el formato del correo.';
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.client == null ? 'Nuevo cliente' : 'Editar cliente',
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
                _field(
                  controller: _rnc,
                  label: 'RNC o cédula (opcional)',
                  keyboardType: TextInputType.number,
                  validator: _validateRnc,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _searchingRnc ? null : _lookupRnc,
                  icon: const Icon(Icons.search),
                  label: Text(
                    _searchingRnc
                        ? 'Consultando la DGII…'
                        : 'Consultar RNC en la DGII',
                  ),
                ),
                gap,
                _field(
                  controller: _name,
                  label: 'Nombre o razón social',
                  validator: _validateName,
                ),
                gap,
                _field(controller: _tradeName, label: 'Nombre comercial'),
                gap,
                _field(
                  controller: _phone,
                  label: 'Teléfono',
                  keyboardType: TextInputType.phone,
                ),
                gap,
                _field(
                  controller: _email,
                  label: 'Correo',
                  keyboardType: TextInputType.emailAddress,
                  validator: _validateEmail,
                ),
                gap,
                _field(controller: _address, label: 'Dirección'),
                gap,
                _field(controller: _notes, label: 'Notas', maxLines: 3),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Guardando…' : 'Guardar cliente'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: maxLines,
      textInputAction: maxLines == 1
          ? TextInputAction.next
          : TextInputAction.newline,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
