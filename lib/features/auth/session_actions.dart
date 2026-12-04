// Esmeralda Soto 2024-1861
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/features/auth/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cerrar sesión: avisa al servidor (si falla, se ignora) y siempre borra el
/// token local y deja la sesión como no autenticada.
Future<void> signOutEverywhere(WidgetRef ref) async {
  try {
    await ref.read(authRepositoryProvider).logout();
  } catch (_) {
    // El token local se borra igual.
  }
  await ref.read(mustChangePasswordProvider.notifier).set(value: false);
  await ref.read(sessionProvider.notifier).signOut();
}
