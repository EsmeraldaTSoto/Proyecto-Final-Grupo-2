// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/auth/data/auth_repository.dart';
import 'package:billify/features/auth/domain/auth_models.dart';
import 'package:billify/features/profile/data/profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
);

/// `true` mientras el usuario entró con una clave temporal y debe cambiarla
/// antes de usar la app. El router debe respetarlo.
class MustChangePasswordNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set({required bool value}) => state = value;
}

final mustChangePasswordProvider =
NotifierProvider<MustChangePasswordNotifier, bool>(
  MustChangePasswordNotifier.new,
);
