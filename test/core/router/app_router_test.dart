import 'package:billify/core/router/app_router.dart';
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/core/storage/token_storage.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/auth/data/must_change_password_storage.dart';
import 'package:billify/features/auth/presentation/login_screen.dart';
import 'package:billify/features/dashboard/domain/dashboard_controller.dart';
import 'package:billify/features/dashboard/domain/dashboard_stats.dart';
import 'package:billify/features/dashboard/presentation/dashboard_screen.dart';
import 'package:billify/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../helpers/in_memory_must_change_password_storage.dart';
import '../../helpers/in_memory_token_storage.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_DO');
  });

  group('appRedirect', () {
    String? go(SessionStatus s, String loc, {bool mustChange = false}) =>
        appRedirect(session: s, mustChangePassword: mustChange, location: loc);

    test('sesión desconocida: siempre a la carga', () {
      expect(go(SessionStatus.unknown, AppRoutes.splash), isNull);
      expect(go(SessionStatus.unknown, AppRoutes.clients), AppRoutes.splash);
    });

    test('desde la carga: al login o al inicio', () {
      expect(
        go(SessionStatus.unauthenticated, AppRoutes.splash),
        AuthRoutes.login,
      );
      expect(go(SessionStatus.authenticated, AppRoutes.splash), AppRoutes.home);
      expect(
        go(SessionStatus.authenticated, AppRoutes.splash, mustChange: true),
        AuthRoutes.changePassword,
      );
    });

    test('fuera de la carga respeta authRedirect', () {
      expect(
        go(SessionStatus.unauthenticated, AppRoutes.clients),
        AuthRoutes.login,
      );
      expect(go(SessionStatus.authenticated, AppRoutes.clients), isNull);
      expect(go(SessionStatus.authenticated, AuthRoutes.login), AppRoutes.home);
    });
  });

  Future<void> pumpApp(WidgetTester tester, String? token) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(InMemoryTokenStorage(token)),
          mustChangePasswordStorageProvider.overrideWithValue(
            InMemoryMustChangePasswordStorage(),
          ),
          dashboardStatsProvider.overrideWith(
                (ref) async => const DashboardStats(),
          ),
        ],
        child: const BillifyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sin token abre el login', (tester) async {
    await pumpApp(tester, null);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('con token abre la barra inferior en Inicio', (tester) async {
    await pumpApp(tester, 'token');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });
}