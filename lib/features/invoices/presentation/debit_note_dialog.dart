import 'package:flutter/material.dart';

/// Datos de la nota de débito (e-CF 33) que escribe el usuario.
class DebitNoteInput {
  const DebitNoteInput({
    required this.reason,
    required this.description,
    required this.amount,
    required this.itbisRate,
  });

  final String reason;
  final String description;
  final double amount;
  final int itbisRate;

  /// Cuerpo de POST /facturas/{id}/nota-debito (corrección de montos).
  Map<String, dynamic> toJson({
    required double latitude,
    required double longitude,
  }) => {
    'codigo_modificacion': 3,
    'motivo': reason,
    'latitud': latitude,
    'longitud': longitude,
    'items': [
      {
        'descripcion': description,
        'cantidad': 1,
        'precio_unitario': amount,
        'tasa_itbis': itbisRate,
        'bien_servicio': 2,
      },
    ],
  };
}

/// Formulario para emitir una nota de débito sobre una factura aceptada.
/// Devuelve [DebitNoteInput] o null si se cancela.
class DebitNoteDialog extends StatefulWidget {
  const DebitNoteDialog({required this.ncf, super.key});

  final String ncf;

  @override
  State<DebitNoteDialog> createState() => _DebitNoteDialogState();
}

class _DebitNoteDialogState extends State<DebitNoteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController(text: 'Recargo por pago tardío');
  final _description = TextEditingController(text: 'Recargo por mora');
  final _amount = TextEditingController();
  int _itbisRate = 18;

  @override
  void dispose() {
    _reason.dispose();
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Campo obligatorio.' : null;

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      DebitNoteInput(
        reason: _reason.text.trim(),
        description: _description.text.trim(),
        amount: double.parse(_amount.text.trim().replaceAll(',', '.')),
        itbisRate: _itbisRate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nota de débito'),
    content: Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Aumenta el monto de la factura ${widget.ncf}.'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reason,
              decoration: const InputDecoration(labelText: 'Motivo'),
              validator: _required,
            ),
            TextFormField(
              controller: _description,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Concepto'),
              validator: _required,
            ),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Monto (RD\$, sin ITBIS)',
              ),
              validator: (value) {
                final amount = double.tryParse(
                  (value ?? '').trim().replaceAll(',', '.'),
                );
                return amount == null || amount <= 0
                    ? 'Escribe un monto mayor que 0.'
                    : null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _itbisRate,
              decoration: const InputDecoration(labelText: 'ITBIS'),
              items: const [
                DropdownMenuItem(value: 18, child: Text('18 %')),
                DropdownMenuItem(value: 16, child: Text('16 %')),
                DropdownMenuItem(value: 0, child: Text('Exento (0 %)')),
              ],
              onChanged: (rate) => setState(() => _itbisRate = rate ?? 18),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Emitir')),
    ],
  );
}
