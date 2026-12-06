// Esmeralda Soto 2024-1861
import 'package:billify/features/company/presentation/company_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class CompanyRoutes {
  static const String company = '/empresa';
}

/// Rutas del módulo de empresa, para agregar al `GoRouter` de la app.
List<RouteBase> companyRoutes() => [
  GoRoute(
    path: CompanyRoutes.company,
    builder: (_, _) => const CompanyScreen(),
  ),
];
