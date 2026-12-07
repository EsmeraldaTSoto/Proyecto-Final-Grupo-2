import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Caché local de respuestas del API para mostrar datos sin internet.
abstract class JsonCache {
  Future<Map<String, dynamic>?> read(String key);
  Future<void> write(String key, Map<String, dynamic> value);

  /// Se llama al iniciar y cerrar sesión: una cuenta no debe ver datos de otra.
  Future<void> clear();
}

/// Guarda hasta [maxEntries] respuestas y descarta primero las más antiguas.
class SharedPreferencesJsonCache implements JsonCache {
  const SharedPreferencesJsonCache();

  static const int maxEntries = 60;
  static const String _prefix = 'cache.';
  static const String _indexKey = 'cache._index';

  @override
  Future<Map<String, dynamic>?> read(String key) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString('$_prefix$key');
    if (raw == null) return null;

    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(String key, Map<String, dynamic> value) async {
    final preferences = await SharedPreferences.getInstance();
    final index = [...?preferences.getStringList(_indexKey)]
      ..remove(key)
      ..add(key);

    while (index.length > maxEntries) {
      await preferences.remove('$_prefix${index.removeAt(0)}');
    }

    await preferences.setString('$_prefix$key', jsonEncode(value));
    await preferences.setStringList(_indexKey, index);
  }

  @override
  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    final keys = preferences.getKeys().where((key) => key.startsWith(_prefix));
    for (final key in keys.toList()) {
      await preferences.remove(key);
    }
  }
}

final jsonCacheProvider = Provider<JsonCache>(
  (ref) => const SharedPreferencesJsonCache(),
);
