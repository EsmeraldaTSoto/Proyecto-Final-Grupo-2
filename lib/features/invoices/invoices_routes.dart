// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/features/invoices/presentation/invoice_detail_screen.dart';
import 'package:billify/features/invoices/presentation/invoices_map_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class InvoiceRoutes {
  /// La lista es la pestaña "Facturas" (`AppRoutes.invoices` en el router).
  static const String list = '/facturas';
  static const String map = '/facturas/mapa';
  static String detail(String id) => '/facturas/$id';
}

/// Rutas del módulo Mis facturas, para agregar al `GoRouter` de la app.
/// El mapa va antes que el detalle para que `/facturas/mapa` no se lea
/// como el id "mapa".
List<RouteBase> invoiceRoutes() => [
  GoRoute(
    path: InvoiceRoutes.map,
    builder: (_, _) => const InvoicesMapScreen(),
  ),
  GoRoute(
    path: '/facturas/:id',
    builder: (_, state) =>
        InvoiceDetailScreen(invoiceId: state.pathParameters['id']!),
  ),
];