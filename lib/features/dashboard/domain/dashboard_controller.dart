import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/features/dashboard/data/dashboard_repository.dart';
import 'package:billify/features/dashboard/domain/dashboard_stats.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum DashboardRangeFilter {
  last7Days('7 días'),
  last30Days('30 días'),
  currentMonth('Este mes'),
  allTime('Todo');

  const DashboardRangeFilter(this.label);
  final String label;
}

class DashboardFilterNotifier extends Notifier<DashboardRangeFilter> {
  @override
  DashboardRangeFilter build() {
    ref.watch(sessionProvider);
    return DashboardRangeFilter.last30Days;
  }

  void selectFilter(DashboardRangeFilter filter) {
    state = filter;
  }
}

final dashboardFilterProvider =
    NotifierProvider<DashboardFilterNotifier, DashboardRangeFilter>(
      DashboardFilterNotifier.new,
    );

final dashboardStatsProvider = FutureProvider.autoDispose<DashboardStats>((
  ref,
) async {
  final session = ref.watch(sessionProvider);
  if (session != SessionStatus.authenticated) {
    return const DashboardStats();
  }

  final filter = ref.watch(dashboardFilterProvider);
  final repository = ref.watch(dashboardRepositoryProvider);

  final now = DateTime.now();
  String? fromDate;
  String? toDate;

  switch (filter) {
    case DashboardRangeFilter.last7Days:
      fromDate = _formatDate(now.subtract(const Duration(days: 6)));
      toDate = _formatDate(now);
      break;
    case DashboardRangeFilter.last30Days:
      fromDate = _formatDate(now.subtract(const Duration(days: 29)));
      toDate = _formatDate(now);
      break;
    case DashboardRangeFilter.currentMonth:
      fromDate = _formatDate(DateTime(now.year, now.month, 1));
      toDate = _formatDate(now);
      break;
    case DashboardRangeFilter.allTime:
      fromDate = null;
      toDate = null;
      break;
  }

  return repository.fetchStatistics(fromDate: fromDate, toDate: toDate);
});

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
