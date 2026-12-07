import 'package:billify/core/network/api_client.dart';
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/features/dashboard/data/dashboard_repository.dart';
import 'package:billify/features/dashboard/domain/dashboard_controller.dart';
import 'package:billify/features/dashboard/domain/dashboard_stats.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSessionNotifier extends SessionNotifier {
  _FakeSessionNotifier(this._initial);
  final SessionStatus _initial;

  @override
  SessionStatus build() => _initial;

  void setStatus(SessionStatus status) => state = status;
}

class _FakeDashboardRepository extends DashboardRepository {
  _FakeDashboardRepository() : super(Dio());

  String? lastFromDate;
  String? lastToDate;
  int calls = 0;

  @override
  Future<DashboardStats> fetchStatistics({
    String? fromDate,
    String? toDate,
  }) async {
    calls++;
    lastFromDate = fromDate;
    lastToDate = toDate;
    return DashboardStats.fromJson({
      'rango': {'desde': fromDate, 'hasta': toDate},
      'resumen': {'facturas': calls, 'total': 1000.0 * calls},
    });
  }
}

void main() {
  group('DashboardRepository', () {
    test('envía query params desde/hasta y desenvuelve data', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'));
      Map<String, dynamic>? capturedQuery;
      String? capturedPath;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            capturedPath = options.path;
            capturedQuery = options.queryParameters;
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'data': {
                    'resumen': {'facturas': 3, 'total': 4500},
                  },
                },
              ),
            );
          },
        ),
      );

      final repo = DashboardRepository(dio);
      final stats = await repo.fetchStatistics(
        fromDate: '2026-12-01',
        toDate: '2026-12-07',
      );

      expect(capturedPath, '/estadisticas');
      expect(capturedQuery, {'desde': '2026-12-01', 'hasta': '2026-12-07'});
      expect(stats.summary.invoicesCount, 3);
      expect(stats.summary.totalAmount, 4500.0);
    });
  });

  group('dashboardStatsProvider', () {
    test(
      'consulta rangos según el filtro y se limpia al cerrar sesión',
      () async {
        final fakeRepo = _FakeDashboardRepository();
        final sessionNotifier = _FakeSessionNotifier(
          SessionStatus.authenticated,
        );

        final container = ProviderContainer(
          overrides: [
            dioProvider.overrideWithValue(Dio()),
            dashboardRepositoryProvider.overrideWithValue(fakeRepo),
            sessionProvider.overrideWith(() => sessionNotifier),
          ],
        );
        addTearDown(container.dispose);

        // Por defecto: last30Days envía desde y hasta
        final initial = await container.read(dashboardStatsProvider.future);
        expect(initial.summary.invoicesCount, 1);
        expect(fakeRepo.lastFromDate, isNotNull);
        expect(fakeRepo.lastToDate, isNotNull);

        // Filtro Todo envía null en ambos parámetros
        container
            .read(dashboardFilterProvider.notifier)
            .selectFilter(DashboardRangeFilter.allTime);
        final allTime = await container.read(dashboardStatsProvider.future);
        expect(allTime.summary.invoicesCount, 2);
        expect(fakeRepo.lastFromDate, isNull);
        expect(fakeRepo.lastToDate, isNull);

        // Al cerrar sesión no conserva estadísticas anteriores
        sessionNotifier.setStatus(SessionStatus.unauthenticated);
        final loggedOut = await container.read(dashboardStatsProvider.future);
        expect(loggedOut.summary.invoicesCount, 0);
        expect(loggedOut.summary.totalAmount, 0.0);
      },
    );
  });
}
