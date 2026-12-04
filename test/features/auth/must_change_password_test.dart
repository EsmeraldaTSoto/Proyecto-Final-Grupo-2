// Esmeralda Soto 2024-1861
import 'package:billify/features/auth/auth_providers.dart';
import 'package:billify/features/auth/data/must_change_password_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/in_memory_must_change_password_storage.dart';

class _ThrowingStorage implements MustChangePasswordStorage {
  @override
  Future<bool> read() async => throw StateError('lectura fallida');

  @override
  Future<void> write({required bool value}) async =>
      throw StateError('escritura fallida');
}

ProviderContainer _container(MustChangePasswordStorage storage) {
  final container = ProviderContainer(
    overrides: [mustChangePasswordStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('sin valor guardado la bandera queda en falso', () async {
    final container = _container(InMemoryMustChangePasswordStorage());

    await container.read(mustChangePasswordProvider.notifier).ready;

    expect(container.read(mustChangePasswordProvider), isFalse);
  });

  test('con valor guardado se restaura en verdadero al abrir la app', () async {
    final container = _container(InMemoryMustChangePasswordStorage(true));

    expect(container.read(mustChangePasswordProvider), isFalse);
    await container.read(mustChangePasswordProvider.notifier).ready;

    expect(container.read(mustChangePasswordProvider), isTrue);
  });

  test('set(true) guarda la bandera y set(false) la borra', () async {
    final storage = InMemoryMustChangePasswordStorage();
    final container = _container(storage);
    final notifier = container.read(mustChangePasswordProvider.notifier);

    await notifier.set(value: true);
    expect(container.read(mustChangePasswordProvider), isTrue);
    expect(storage.value, isTrue);

    await notifier.set(value: false);
    expect(container.read(mustChangePasswordProvider), isFalse);
    expect(storage.value, isFalse);
  });

  test(
    'un cambio hecho mientras se lee el valor guardado no se pisa',
    () async {
      final storage = InMemoryMustChangePasswordStorage(true);
      final container = _container(storage);
      final notifier = container.read(mustChangePasswordProvider.notifier);

      await notifier.set(value: false);
      await notifier.ready;

      expect(container.read(mustChangePasswordProvider), isFalse);
    },
  );

  test('si el almacenamiento falla, la bandera sigue en memoria', () async {
    final container = _container(_ThrowingStorage());
    final notifier = container.read(mustChangePasswordProvider.notifier);

    await notifier.ready;
    expect(container.read(mustChangePasswordProvider), isFalse);

    await notifier.set(value: true);
    expect(container.read(mustChangePasswordProvider), isTrue);
  });
}
