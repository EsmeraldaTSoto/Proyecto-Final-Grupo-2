// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/features/videos/presentation/videos_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class VideoRoutes {
  static const String list = '/videos';
}

/// Rutas del módulo de videos, para agregar al `GoRouter` de la app.
List<RouteBase> videoRoutes() => [
  GoRoute(path: VideoRoutes.list, builder: (_, _) => const VideosScreen()),
];
