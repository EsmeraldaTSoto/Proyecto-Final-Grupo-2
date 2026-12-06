import 'package:billify/core/storage/json_cache.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum SessionStatus { unknown, authenticated, unauthenticated }

/// Estado de sesion de la app. El router redirige según este estado.
///
/// - Al iniciar queda en `unknown` mientras lee el token guardado.
/// - `signIn(token)` lo usa el login (rol 2) tras una respuesta exitosa.
/// - `signOut()` lo usa "cerrar sesion".
/// - `handleSessionExpired()` lo invoca el interceptor ante un 401 con token.
class SessionNotifier extends Notifier<SessionStatus> {
  @override
  SessionStatus build() {
    _restore();
    return SessionStatus.unknown;
  }

  TokenStorage get _storage => ref.read(tokenStorageProvider);

  Future<void> _restore() async {
    String? token;
    try {
      token = await _storage.read();
    } catch (_) {
      token = null;
    }
    // Si el usuario ya inicio o cerro sesion mientras se leia, no sobrescribir.
    if (!ref.mounted || state != SessionStatus.unknown) return;
    state = (token != null && token.isNotEmpty)
        ? SessionStatus.authenticated
        : SessionStatus.unauthenticated;
  }

  /// Borra la caché para que otra cuenta no vea datos de la anterior.
  Future<void> _clearCache() async {
    try {
      await ref.read(jsonCacheProvider).clear();
    } catch (_) {
      // Sin caché la app funciona igual, solo sin modo sin conexión.
    }
  }

  Future<void> signIn(String token) async {
    await _clearCache();
    await _storage.write(token);
    state = SessionStatus.authenticated;
  }

  Future<void> signOut() async {
    await _storage.delete();
    await _clearCache();
    state = SessionStatus.unauthenticated;
  }

  /// El interceptor ya borro el token; solo falta actualizar el estado.
  Future<void> handleSessionExpired() async {
    if (!ref.mounted) return;
    state = SessionStatus.unauthenticated;
    await _clearCache();
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionStatus>(
  SessionNotifier.new,
);
