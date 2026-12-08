import 'package:billify/core/theme/theme_mode.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/invoicing/invoicing_routes.dart';
import 'package:billify/features/news/news_routes.dart';
import 'package:billify/features/forum/forum_routes.dart';
import 'package:billify/features/products/products_routes.dart';
import 'package:billify/features/qr_verification/qr_verification_routes.dart';
import 'package:billify/features/videos/videos_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:billify/features/company/company_routes.dart';

/// Barra inferior de la app. Cada pestaña guarda su propia pila de pantallas.
class AppShell extends StatelessWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      // Tocar la pestaña activa vuelve a su primera pantalla.
      onDestinationSelected: (i) =>
          shell.goBranch(i, initialLocation: i == shell.currentIndex),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Inicio'),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          label: 'Facturas',
        ),
        NavigationDestination(
          icon: Icon(Icons.people_outline),
          label: 'Clientes',
        ),
        NavigationDestination(icon: Icon(Icons.menu), label: 'Más'),
      ],
    ),
  );
}

/// Pestaña "Más": enlaces a los módulos que no tienen pestaña propia.
/// Cada rol agrega aquí su entrada cuando su pantalla esté en `main`.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Más')),
    body: ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.dark_mode_outlined),
          title: const Text('Tema'),
          trailing: SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_outlined),
                tooltip: 'Como el teléfono',
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_outlined),
                tooltip: 'Claro',
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_outlined),
                tooltip: 'Oscuro',
              ),
            ],
            selected: {ref.watch(themeModeProvider)},
            onSelectionChanged: (selection) =>
                ref.read(themeModeProvider.notifier).setMode(selection.first),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.add_box_outlined),
          title: const Text('Emitir factura'),
          onTap: () => context.push(InvoicingRoutes.emit),
        ),
        ListTile(
          leading: const Icon(Icons.inventory_2_outlined),
          title: const Text('Productos y servicios'),
          onTap: () => context.push(ProductRoutes.list),
        ),
        ListTile(
          leading: const Icon(Icons.newspaper_outlined),
          title: const Text('Noticias'),
          onTap: () => context.push(NewsRoutes.list),
        ),
        ListTile(
          leading: const Icon(Icons.play_circle_outline),
          title: const Text('Videos'),
          onTap: () => context.push(VideoRoutes.list),
        ),
        ListTile(
          leading: const Icon(Icons.forum_outlined),
          title: const Text('Foro'),
          onTap: () => context.push(ForumRoutes.list),
        ),
        ListTile(
          leading: const Icon(Icons.qr_code_scanner),
          title: const Text('Verificar factura (QR)'),
          onTap: () => context.push(QrVerificationRoutes.scanner),
        ),
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text('Mi perfil'),
          onTap: () => context.push(AuthRoutes.profile),
        ),
        ListTile(
          leading: const Icon(Icons.business_outlined),
          title: const Text('Mi empresa'),
          onTap: () => context.push(CompanyRoutes.company),
        ),
      ],
    ),
  );
}
