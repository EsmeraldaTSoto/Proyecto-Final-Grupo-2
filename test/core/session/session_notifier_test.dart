// Esmeralda Soto 2024-1861
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryTokenStorage implements TokenStorage {
  _MemoryTokenStorage([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> delete() async => token = null;
}

ProviderContainer _container(_MemoryTokenStorage storage) {
  final container = ProviderContainer(
    overrides: [tokenStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('sin token guardado la sesión queda no autenticada', () async {
    final container = _container(_MemoryTokenStorage());

    expect(container.read(sessionProvider), SessionStatus.unknown);
    await pumpEventQueue();

    expect(container.read(sessionProvider), SessionStatus.unauthenticated);
  });

  test('con token guardado la sesión se restaura como autenticada', () async {
    final container = _container(_MemoryTokenStorage('20240000.abc'));

    container.read(sessionProvider);
    await pumpEventQueue();

    expect(container.read(sessionProvider), SessionStatus.authenticated);
  });

  test('signIn guarda el token y autentica', () async {
    final storage = _MemoryTokenStorage();
    final container = _container(storage);
    await container.read(sessionProvider.notifier).signIn('20240000.abc');

    expect(storage.token, '20240000.abc');
    expect(container.read(sessionProvider), SessionStatus.authenticated);
  });

  test('signOut borra el token y desautentica', () async {
    final storage = _MemoryTokenStorage('20240000.abc');
    final container = _container(storage);
    container.read(sessionProvider);
    await pumpEventQueue();

    await container.read(sessionProvider.notifier).signOut();

    expect(storage.token, isNull);
    expect(container.read(sessionProvider), SessionStatus.unauthenticated);
  });

  test('handleSessionExpired deja la sesión no autenticada', () async {
    final container = _container(_MemoryTokenStorage('20240000.abc'));
    container.read(sessionProvider);
    await pumpEventQueue();

    await container.read(sessionProvider.notifier).handleSessionExpired();

    expect(container.read(sessionProvider), SessionStatus.unauthenticated);
  });
}
