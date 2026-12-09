import 'package:flutter/material.dart';

/// Pide el nombre del borrador. Devuelve el nombre o null si se cancela.
/// El controlador vive en el estado del diálogo: liberarlo justo después de
/// `showDialog` falla porque el campo sigue en pantalla durante la animación.
class DraftNameDialog extends StatefulWidget {
  const DraftNameDialog({required this.initialName, super.key});

  final String initialName;

  @override
  State<DraftNameDialog> createState() => _DraftNameDialogState();
}

class _DraftNameDialogState extends State<DraftNameDialog> {
  late final _controller = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Guardar borrador'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: 80,
      decoration: const InputDecoration(labelText: 'Nombre'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
        child: const Text('Guardar'),
      ),
    ],
  );
}
