import 'package:flutter/material.dart';

/// Pantalla provisional para una pestaña cuyo módulo aún no está en `main`.
/// Cada rol la reemplaza por su pantalla real en `app_router.dart`.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    required this.title,
    required this.owner,
    super.key,
  });

  final String title;
  final String owner;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(child: Text('En construcción ($owner)')),
  );
}
