// Esmeralda Soto 2024-1861
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/in_memory_token_storage.dart';

ProviderContainer _container(InMemoryTokenStorage storage) {
  final container = ProviderContainer(
    overrides: [tokenStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('sin token guardado la sesión queda no autenticada', () async {
    final container = _container(InMemoryTokenStorage());

    expect(container.read(sessionProvider), SessionStatus.unknown);
    await pumpEventQueue();

    expect(container.read(sessionProvider), SessionStatus.unauthenticated);
  });

  test('con token guardado la sesión se restaura como autenticada', () async {
    final container = _container(InMemoryTokenStorage('20240000.abc'));

    container.read(sessionProvider);
    await pumpEventQueue();

    expect(container.read(sessionProvider), SessionStatus.authenticated);
  });

  test('signIn guarda el token y autentica', () async {
    final storage = InMemoryTokenStorage();
    final container = _container(storage);
    await container.read(sessionProvider.notifier).signIn('20240000.abc');

    expect(storage.token, '20240000.abc');
    expect(container.read(sessionProvider), SessionStatus.authenticated);
  });

  test('signOut borra el token y desautentica', () async {
    final storage = InMemoryTokenStorage('20240000.abc');
    final container = _container(storage);
    container.read(sessionProvider);
    await pumpEventQueue();

    await container.read(sessionProvider.notifier).signOut();

    expect(storage.token, isNull);
    expect(container.read(sessionProvider), SessionStatus.unauthenticated);
  });

  test('handleSessionExpired deja la sesión no autenticada', () async {
    final container = _container(InMemoryTokenStorage('20240000.abc'));
    container.read(sessionProvider);
    await pumpEventQueue();

    await container.read(sessionProvider.notifier).handleSessionExpired();

    expect(container.read(sessionProvider), SessionStatus.unauthenticated);
  });
}
