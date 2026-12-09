import 'package:billify/features/drafts/domain/saved_draft.dart';
import 'package:billify/features/invoicing/presentation/invoicing_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class InvoicingRoutes {
  static const String emit = '/facturar';
}

/// Rutas del módulo de emisión de facturas, para agregar al `GoRouter` de la app.
List<RouteBase> invoicingRoutes() => [
  GoRoute(
    path: InvoicingRoutes.emit,
    builder: (_, state) => InvoicingScreen(
      resume: state.extra is SavedDraft ? state.extra as SavedDraft : null,
    ),
  ),
];
