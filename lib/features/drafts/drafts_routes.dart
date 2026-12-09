import 'package:billify/features/drafts/presentation/drafts_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class DraftsRoutes {
  static const String list = '/borradores';
}

/// Rutas del módulo de borradores, para agregar al `GoRouter` de la app.
List<RouteBase> draftsRoutes() => [
  GoRoute(path: DraftsRoutes.list, builder: (_, _) => const DraftsScreen()),
];
