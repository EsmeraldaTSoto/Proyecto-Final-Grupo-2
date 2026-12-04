import 'package:flutter/material.dart';

/// Carga a pantalla completa mientras llegan los datos.
/// Uso: `loading: () => const LoadingView()` en un `AsyncValue.when`.
class LoadingView extends StatelessWidget {
  const LoadingView({this.message, super.key});

  /// Texto opcional debajo del indicador, p. ej. "Cargando facturas…".
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(semanticsLabel: message ?? 'Cargando'),
        if (message != null) ...[
          const SizedBox(height: 16),
          Text(message!, textAlign: TextAlign.center),
        ],
      ],
    ),
  );
}
