// Esmeralda Soto 2024-1861
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/features/auth/presentation/change_password_screen.dart';
import 'package:billify/features/auth/presentation/login_screen.dart';
import 'package:billify/features/auth/presentation/recover_password_screen.dart';
import 'package:billify/features/auth/presentation/register_screen.dart';
import 'package:billify/features/profile/presentation/profile_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class AuthRoutes {
  static const String login = '/login';
  static const String register = '/registro';
  static const String recover = '/recuperar-clave';
  static const String changePassword = '/cambiar-clave';
  static const String profile = '/perfil';

  /// Pantalla a la que se va tras iniciar sesión: el Inicio. Coincide con
  /// `AppRoutes.home` en `app_router.dart`, que toma este valor.
  static const String afterAuth = '/';

  /// Rutas accesibles sin sesión.
  static const Set<String> publicRoutes = {login, register, recover};
}

/// Rutas del módulo de cuenta, para agregar al `GoRouter` de la app.
List<RouteBase> authRoutes() => [
  GoRoute(path: AuthRoutes.login, builder: (_, _) => const LoginScreen()),
  GoRoute(path: AuthRoutes.register, builder: (_, _) => const RegisterScreen()),
  GoRoute(
    path: AuthRoutes.recover,
    builder: (_, _) => const RecoverPasswordScreen(),
  ),
  GoRoute(
    path: AuthRoutes.changePassword,
    builder: (_, _) => const ChangePasswordScreen(),
  ),
  GoRoute(path: AuthRoutes.profile, builder: (_, _) => const ProfileScreen()),
];

/// Lógica de redirección según la sesión. Se usa dentro del `redirect` del
/// `GoRouter`: `redirect: (context, state) => authRedirect(...)`.
///
/// - Sesión desconocida: no redirige (el router puede mostrar una carga).
/// - Sin sesión: solo deja entrar a login, registro y recuperar clave.
/// - Con sesión y clave temporal: obliga a pasar por cambiar clave.
/// - Con sesión: saca al usuario de login, registro y recuperar clave.
String? authRedirect({
  required SessionStatus session,
  required bool mustChangePassword,
  required String location,
}) {
  final isPublic = AuthRoutes.publicRoutes.contains(location);
  switch (session) {
    case SessionStatus.unknown:
      return null;
    case SessionStatus.unauthenticated:
      return isPublic ? null : AuthRoutes.login;
    case SessionStatus.authenticated:
      if (mustChangePassword) {
        return location == AuthRoutes.changePassword
            ? null
            : AuthRoutes.changePassword;
      }
      return isPublic ? AuthRoutes.afterAuth : null;
  }
}
