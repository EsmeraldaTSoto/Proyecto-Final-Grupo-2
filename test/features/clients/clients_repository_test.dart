import 'package:billify/features/clients/data/clients_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/in_memory_json_cache.dart';

void main() {
  ClientsRepository build(FakeAdapter adapter, InMemoryJsonCache cache) {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter;
    return ClientsRepository(dio, cache);
  }

  final body = {
    'ok': true,
    'total': 1,
    'clientes': [
      {'id': 'c1', 'nombre': 'Ferretería Lima'},
    ],
  };

  test('sin internet muestra la última lista guardada', () async {
    final cache = InMemoryJsonCache();
    var online = true;
    final adapter = FakeAdapter((options) {
      if (online) return jsonResponse(body, 200);
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    });
    final repository = build(adapter, cache);

    final live = await repository.list(query: 'lima');
    expect(live.fromCache, isFalse);

    online = false;
    final offline = await repository.list(query: 'lima');

    expect(offline.fromCache, isTrue);
    expect(offline.total, 1);
    expect(offline.clients.single.name, 'Ferretería Lima');
  });

  test('sin internet y sin lista guardada falla con el error de red', () async {
    final adapter = FakeAdapter(
      (options) => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      ),
    );

    await expectLater(
      build(adapter, InMemoryJsonCache()).list(),
      throwsA(isA<DioException>()),
    );
  });

  test('cada búsqueda y página usa su propia entrada de caché', () async {
    final cache = InMemoryJsonCache();
    final adapter = FakeAdapter((_) => jsonResponse(body, 200));
    final repository = build(adapter, cache);

    await repository.list();
    await repository.list(query: 'lima');
    await repository.list(page: 2);

    expect(cache.entries.length, 3);
  });
}
