import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/storage/json_cache.dart';

class CachedJson {
  const CachedJson(this.data, {required this.fromCache});

  final Map<String, dynamic> data;
  final bool fromCache;
}

/// Solo la falta de conexión (o el tiempo agotado) devuelve lo último guardado
/// en [cache]; cualquier otro error se propaga. Editar o eliminar no invalida
/// la caché: sin conexión puede verse la versión anterior.
Future<CachedJson> fetchJsonCached({
  required JsonCache? cache,
  required String key,
  required Future<Map<String, dynamic>> Function() fetch,
}) async {
  try {
    final data = await fetch();
    if (cache != null) {
      try {
        await cache.write(key, data);
      } catch (_) {
        // Guardar es un extra: si falla, la respuesta en vivo sigue valiendo.
      }
    }
    return CachedJson(data, fromCache: false);
  } catch (error) {
    if (cache == null || ApiException.from(error) is! NetworkException) {
      rethrow;
    }

    Map<String, dynamic>? saved;
    try {
      saved = await cache.read(key);
    } catch (_) {
      saved = null;
    }
    if (saved == null) rethrow;

    return CachedJson(saved, fromCache: true);
  }
}
