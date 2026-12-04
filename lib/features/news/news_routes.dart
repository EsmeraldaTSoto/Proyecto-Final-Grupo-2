import 'package:billify/features/news/presentation/news_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class NewsRoutes {
  static const String list = '/noticias';
}

/// Rutas del módulo de noticias, para agregar al `GoRouter` de la app.
List<RouteBase> newsRoutes() => [
  GoRoute(path: NewsRoutes.list, builder: (_, _) => const NewsScreen()),
];
