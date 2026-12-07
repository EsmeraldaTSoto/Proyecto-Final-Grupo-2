import 'package:billify/core/storage/json_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const cache = SharedPreferencesJsonCache();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('guarda y lee una respuesta', () async {
    await cache.write('clients', {'total': 2});

    expect(await cache.read('clients'), {'total': 2});
    expect(await cache.read('otra'), isNull);
  });

  test('clear borra solo lo guardado por la caché', () async {
    SharedPreferences.setMockInitialValues({'auth_flag': true});
    await cache.write('clients', {'total': 2});

    await cache.clear();

    expect(await cache.read('clients'), isNull);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('auth_flag'), isTrue);
  });

  test('descarta las respuestas más antiguas al pasar el máximo', () async {
    for (var i = 0; i <= SharedPreferencesJsonCache.maxEntries; i++) {
      await cache.write('k$i', {'i': i});
    }

    expect(await cache.read('k0'), isNull);
    expect(await cache.read('k1'), {'i': 1});
    expect(await cache.read('k${SharedPreferencesJsonCache.maxEntries}'), {
      'i': SharedPreferencesJsonCache.maxEntries,
    });
  });
}
