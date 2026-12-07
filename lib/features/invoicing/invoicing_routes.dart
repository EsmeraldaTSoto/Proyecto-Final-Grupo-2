import 'package:billify/core/router/app_router.dart';
import 'package:billify/features/invoicing/presentation/invoicing_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class InvoicingRoutes {
  static const String emit = AppRoutes.invoicing;
}

/// Rutas del módulo de emisión de facturas, para agregar al `GoRouter` de la app.
List<RouteBase> invoicingRoutes() => [
  GoRoute(
    path: AppRoutes.invoicing,
    builder: (_, _) => const InvoicingScreen(),
  ),
];
