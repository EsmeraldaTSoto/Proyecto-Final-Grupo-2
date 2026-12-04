import 'package:flutter/material.dart';

/// Tema de la app. Las pantallas leen colores de `Theme.of(context)`, nunca
/// colores fijos, para que el modo oscuro funcione sin tocar cada pantalla.
abstract final class AppTheme {
  static const Color _seed = Color(0xFF0B6E4F);

  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: brightness),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}
