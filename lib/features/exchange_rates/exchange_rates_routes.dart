import 'package:billify/features/exchange_rates/presentation/exchange_rates_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class ExchangeRatesRoutes {
  static const String list = '/tasas';
}

/// Rutas del módulo de tasas de cambio, para agregar al `GoRouter` de la app.
List<RouteBase> exchangeRatesRoutes() => [
  GoRoute(
    path: ExchangeRatesRoutes.list,
    builder: (_, _) => const ExchangeRatesScreen(),
  ),
];
