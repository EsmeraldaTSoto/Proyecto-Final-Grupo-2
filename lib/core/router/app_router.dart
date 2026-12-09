import 'package:billify/core/router/app_shell.dart';
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/auth/auth_providers.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/clients/presentation/clients_screen.dart';
import 'package:billify/features/company/company_routes.dart';
import 'package:billify/features/dashboard/presentation/dashboard_screen.dart';
import 'package:billify/features/invoices/invoices_routes.dart';
import 'package:billify/features/invoices/presentation/invoices_screen.dart';
import 'package:billify/features/invoicing/invoicing_routes.dart';
import 'package:billify/features/news/news_routes.dart';
import 'package:billify/features/drafts/drafts_routes.dart';
import 'package:billify/features/exchange_rates/exchange_rates_routes.dart';
import 'package:billify/features/forum/forum_routes.dart';
import 'package:billify/features/products/products_routes.dart';
import 'package:billify/features/qr_verification/qr_verification_routes.dart';
import 'package:billify/features/videos/videos_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

abstract final class AppRoutes {
  static const String splash = '/cargando';
  static const String home = AuthRoutes.afterAuth;
  static const String invoices = '/facturas';
  static const String clients = '/clientes';
  static const String more = '/mas';
}

/// Router de la app. Cada módulo agrega sus rutas en su pestaña (rama) o,
/// si son pantallas sin barra inferior, en la lista de arriba como `authRoutes()`.
final routerProvider = Provider<GoRouter>((ref) {
  // Avisa al router que vuelva a evaluar `redirect` cuando cambia la sesión.
  final refresh = ValueNotifier(0);
  ref
    ..listen(sessionProvider, (_, _) => refresh.value++)
    ..listen(mustChangePasswordProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (_, state) => appRedirect(
      session: ref.read(sessionProvider),
      mustChangePassword: ref.read(mustChangePasswordProvider),
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, _) => const Scaffold(body: LoadingView()),
      ),
      ...authRoutes(),
      ...companyRoutes(),
      ...productRoutes(),
      ...newsRoutes(),
      ...videoRoutes(),
      ...forumRoutes(),
      ...qrVerificationRoutes(),
      ...exchangeRatesRoutes(),
      ...draftsRoutes(),
      ...invoiceRoutes(),
      ...invoicingRoutes(),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          _branch(AppRoutes.home, const DashboardScreen()),
          _branch(AppRoutes.invoices, const InvoicesScreen()),
          _branch(AppRoutes.clients, const ClientsScreen()),
          _branch(AppRoutes.more, const MoreScreen()),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (_, _) => screen)],
);

/// Mientras se lee el token muestra la carga; después aplica [authRedirect].
/// Desde la carga se sale al inicio (o al login si no hay sesión).
String? appRedirect({
  required SessionStatus session,
  required bool mustChangePassword,
  required String location,
}) {
  final onSplash = location == AppRoutes.splash;
  if (session == SessionStatus.unknown) {
    return onSplash ? null : AppRoutes.splash;
  }
  final target = authRedirect(
    session: session,
    mustChangePassword: mustChangePassword,
    location: onSplash ? AppRoutes.home : location,
  );
  return target ?? (onSplash ? AppRoutes.home : null);
}
