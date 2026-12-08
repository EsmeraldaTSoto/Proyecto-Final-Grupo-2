import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// shortcut: se guarda en secure storage porque ya es dependencia; no es secreto.
final themeModeStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

/// Tema elegido por el usuario en "Más": sistema, claro u oscuro.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _key = 'theme_mode';

  /// Termina cuando ya se leyó el tema guardado; `main` lo espera para que
  /// la app no arranque en un tema y cambie al instante.
  late Future<void> ready;

  @override
  ThemeMode build() {
    ready = _restore();
    return ThemeMode.system;
  }

  FlutterSecureStorage get _storage => ref.read(themeModeStorageProvider);

  Future<void> _restore() async {
    try {
      final stored = await _storage.read(key: _key);
      final mode = ThemeMode.values.asNameMap()[stored];
      if (mode != null && ref.mounted) state = mode;
    } catch (_) {
      // Sin almacenamiento se queda el tema del sistema.
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    try {
      await _storage.write(key: _key, value: mode.name);
    } catch (_) {
      // El cambio aplica igual; solo no se recuerda al reabrir.
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
