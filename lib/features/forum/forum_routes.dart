// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/features/forum/presentation/forum_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class ForumRoutes {
  static const String list = '/foro';
}

/// Rutas del módulo de foro, para agregar al `GoRouter` de la app.
List<RouteBase> forumRoutes() => [
  GoRoute(path: ForumRoutes.list, builder: (_, _) => const ForumScreen()),
];