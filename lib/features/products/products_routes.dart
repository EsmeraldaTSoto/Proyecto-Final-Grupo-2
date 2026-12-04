import 'package:billify/features/products/presentation/products_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class ProductRoutes {
  static const String list = '/productos';
}

/// Rutas del módulo de productos, para agregar al `GoRouter` de la app.
List<RouteBase> productRoutes() => [
  GoRoute(path: ProductRoutes.list, builder: (_, _) => const ProductsScreen()),
];
