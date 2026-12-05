// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/auth/data/auth_repository.dart';
import 'package:billify/features/auth/domain/auth_models.dart';
import 'package:billify/features/profile/data/profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:billify/features/auth/data/must_change_password_storage.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider)),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(dioProvider)),
);

/// Usuario de la sesión actual (`GET /auth/me`). Se vuelve a pedir cada vez
/// que se abre el perfil.
final currentUserProvider = FutureProvider.autoDispose<AppUser>(
  (ref) => ref.watch(authRepositoryProvider).me(),
  retry: (retryCount, error) => null,
);

/// `true` mientras el usuario entró con una clave temporal y debe cambiarla
/// antes de usar la app. El router debe respetarlo. Se guarda en el teléfono
/// para que siga valiendo si la app se cierra antes de cambiar la clave.
class MustChangePasswordNotifier extends Notifier<bool> {
  bool _changedByUser = false;

  /// Termina cuando ya se leyó el valor guardado. El splash o `main` pueden
  /// esperarlo antes de decidir a qué pantalla ir.
  late Future<void> ready;

  @override
  bool build() {
    _changedByUser = false;
    ready = _restore();
    return false;
  }

  MustChangePasswordStorage get _storage =>
      ref.read(mustChangePasswordStorageProvider);

  Future<void> _restore() async {
    var stored = false;
    try {
      stored = await _storage.read();
    } catch (_) {
      stored = false;
    }
    // Si ya se cambió mientras se leía, no sobrescribir.
    if (!ref.mounted || _changedByUser) return;
    state = stored;
  }

  /// Cambia la bandera y la guarda. Si el almacenamiento falla, la bandera
  /// sigue valiendo en memoria durante esta sesión de la app.
  Future<void> set({required bool value}) async {
    _changedByUser = true;
    state = value;
    try {
      await _storage.write(value: value);
    } catch (_) {
      // Se queda solo en memoria.
    }
  }
}

final mustChangePasswordProvider =
    NotifierProvider<MustChangePasswordNotifier, bool>(
      MustChangePasswordNotifier.new,
    );
