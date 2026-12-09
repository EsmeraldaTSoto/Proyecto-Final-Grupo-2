import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/exchange_rates/domain/exchange_rates.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// GET /tasas: tasas referenciales contra el peso y conversión opcional.
class ExchangeRatesRepository {
  const ExchangeRatesRepository(this._dio);

  final Dio _dio;

  Future<ExchangeRates> fetch({
    double? amount,
    String? from,
    String? to,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.exchangeRates,
      queryParameters: {'monto': ?amount, 'de': ?from, 'a': ?to},
    );
    return ExchangeRates.fromJson(response.data ?? const {});
  }
}

final exchangeRatesRepositoryProvider = Provider<ExchangeRatesRepository>(
  (ref) => ExchangeRatesRepository(ref.watch(dioProvider)),
);
