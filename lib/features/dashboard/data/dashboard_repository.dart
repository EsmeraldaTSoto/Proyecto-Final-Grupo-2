import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/dashboard/domain/dashboard_stats.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DashboardRepository {
  const DashboardRepository(this._dio);

  final Dio _dio;

  Future<DashboardStats> fetchStatistics({
    String? fromDate,
    String? toDate,
  }) async {
    final queryParams = <String, dynamic>{
      if (fromDate != null && fromDate.trim().isNotEmpty)
        'desde': fromDate.trim(),
      if (toDate != null && toDate.trim().isNotEmpty) 'hasta': toDate.trim(),
    };

    final response = await _dio.get(
      ApiEndpoints.statistics,
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    final body = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : const <String, dynamic>{};
    final data = body['data'] is Map<String, dynamic>
        ? body['data'] as Map<String, dynamic>
        : body;

    return DashboardStats.fromJson(data);
  }
}

final dashboardRepositoryProvider = Provider<DashboardRepository>(
      (ref) => DashboardRepository(ref.watch(dioProvider)),
);