import 'package:billify/core/storage/cached_fetch.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/in_memory_json_cache.dart';

void main() {
  DioException noConnection() => DioException(
    requestOptions: RequestOptions(path: '/x'),
    type: DioExceptionType.connectionError,
  );

  DioException serverError() => DioException(
    requestOptions: RequestOptions(path: '/x'),
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: RequestOptions(path: '/x'),
      statusCode: 500,
    ),
  );

  test('con internet devuelve la respuesta y la guarda', () async {
    final cache = InMemoryJsonCache();

    final result = await fetchJsonCached(
      cache: cache,
      key: 'k',
      fetch: () async => {'total': 3},
    );

    expect(result.fromCache, isFalse);
    expect(result.data, {'total': 3});
    expect(cache.entries['k'], {'total': 3});
  });

  test('sin internet devuelve lo último guardado', () async {
    final cache = InMemoryJsonCache();
    cache.entries['k'] = {'total': 7};

    final result = await fetchJsonCached(
      cache: cache,
      key: 'k',
      fetch: () async => throw noConnection(),
    );

    expect(result.fromCache, isTrue);
    expect(result.data, {'total': 7});
  });

  test('sin internet y sin nada guardado propaga el error', () async {
    await expectLater(
      fetchJsonCached(
        cache: InMemoryJsonCache(),
        key: 'k',
        fetch: () async => throw noConnection(),
      ),
      throwsA(isA<DioException>()),
    );
  });

  test('un error del servidor no se tapa con la caché', () async {
    final cache = InMemoryJsonCache();
    cache.entries['k'] = {'total': 7};

    await expectLater(
      fetchJsonCached(
        cache: cache,
        key: 'k',
        fetch: () async => throw serverError(),
      ),
      throwsA(isA<DioException>()),
    );
  });

  test('sin caché configurada se comporta como una llamada normal', () async {
    await expectLater(
      fetchJsonCached(
        cache: null,
        key: 'k',
        fetch: () async => throw noConnection(),
      ),
      throwsA(isA<DioException>()),
    );
  });
}
