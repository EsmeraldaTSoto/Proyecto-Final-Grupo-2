import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/dashboard/data/dashboard_repository.dart';
import 'package:billify/features/dashboard/domain/dashboard_stats.dart';
import 'package:billify/features/dashboard/presentation/dashboard_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _AuthSessionNotifier extends SessionNotifier {
  @override
  SessionStatus build() => SessionStatus.authenticated;
}

class _StubDashboardRepository extends DashboardRepository {
  _StubDashboardRepository({required this.handler}) : super(Dio());

  final Future<DashboardStats> Function(String? fromDate, String? toDate)
  handler;

  @override
  Future<DashboardStats> fetchStatistics({String? fromDate, String? toDate}) =>
      handler(fromDate, toDate);
}

Widget _wrapWithApp(DashboardRepository repo) {
  return ProviderScope(
    overrides: [
      sessionProvider.overrideWith(_AuthSessionNotifier.new),
      dashboardRepositoryProvider.overrideWithValue(repo),
    ],
    child: const MaterialApp(
      locale: Locale('es', 'DO'),
      supportedLocales: [Locale('es', 'DO'), Locale('es'), Locale('en')],
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: DashboardScreen(),
    ),
  );
}

void main() {
  testWidgets('muestra LoadingView mientras carga y luego KPIs y rankings', (
    tester,
  ) async {
    final repo = _StubDashboardRepository(
      handler: (_, _) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return DashboardStats.fromJson({
          'rango': {'desde': '2026-11-08', 'hasta': '2026-12-07'},
          'resumen': {
            'facturas': 5,
            'total': 25000.0,
            'itbis': 3813.56,
            'promedio': 5000.0,
            'factura_mayor': 10000.0,
            'clientes': 3,
            'productos': 4,
          },
          'por_estado': {
            'aceptado': 4,
            'aceptado_obs': 1,
            'enviado': 0,
            'rechazado': 0,
          },
          'por_tipo': [
            {
              'tipo_ecf': '31',
              'nombre': 'Crédito Fiscal',
              'cantidad': 5,
              'total': 25000.0,
              'itbis': 3813.56,
            },
          ],
          'por_dia': [
            {
              'periodo': '2026-12-07',
              'cantidad': 5,
              'total': 25000.0,
              'itbis': 3813.56,
            },
          ],
          'por_mes': [
            {
              'periodo': '2026-12',
              'cantidad': 5,
              'total': 25000.0,
              'itbis': 3813.56,
            },
          ],
          'top_clientes': [
            {
              'rnc': '101845921',
              'nombre': 'Cliente Demo SRL',
              'cantidad': 5,
              'total': 25000.0,
            },
          ],
          'top_productos': [
            {
              'descripcion': 'Plan Mensual',
              'cantidad': 5,
              'veces': 5,
              'total': 25000.0,
            },
          ],
        });
      },
    );

    await tester.pumpWidget(_wrapWithApp(repo));
    expect(find.byType(LoadingView), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.text('Inicio · Resumen'), findsOneWidget);
    expect(find.text('Total Facturado'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Aceptados: 4'), findsOneWidget);

    // Cambiar vista de gráfico a Por tipo
    await tester.tap(find.text('Por tipo'));
    await tester.pumpAndSettle();
    expect(find.text('31 · Crédito Fiscal'), findsOneWidget);

    // Hacer scroll para verificar Top Clientes y Top Productos
    await tester.scrollUntilVisible(
      find.text('Cliente Demo SRL'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Cliente Demo SRL'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Plan Mensual'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Plan Mensual'), findsOneWidget);
  });

  testWidgets('muestra ErrorView cuando falla el repositorio', (tester) async {
    final repo = _StubDashboardRepository(
      handler: (_, _) => Future.error(Exception('Error de red')),
    );

    await tester.pumpWidget(_wrapWithApp(repo));
    await tester.pumpAndSettle();

    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });
}
