import 'package:billify/core/storage/json_cache.dart';

/// [JsonCache] en memoria para pruebas; [entries] deja ver lo guardado.
class InMemoryJsonCache implements JsonCache {
  final Map<String, Map<String, dynamic>> entries = {};

  @override
  Future<Map<String, dynamic>?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, Map<String, dynamic> value) async {
    entries[key] = value;
  }

  @override
  Future<void> clear() async => entries.clear();
}
