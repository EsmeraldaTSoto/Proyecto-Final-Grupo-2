import 'package:billify/core/theme/theme_mode.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/invoicing/invoicing_routes.dart';
import 'package:billify/features/news/news_routes.dart';
import 'package:billify/features/drafts/drafts_routes.dart';
import 'package:billify/features/exchange_rates/exchange_rates_routes.dart';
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

/// Pestaña "Más": todos los módulos agrupados por sección.
/// Cada rol agrega aquí su entrada cuando su pantalla esté en `main`.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Inicio, Facturas y Clientes son pestañas: se cambia de pestaña.
    void goTab(int index) =>
        StatefulNavigationShell.of(context).goBranch(index);
    void open(String location) => context.push(location);

    return Scaffold(
      appBar: AppBar(title: const Text('Más')),
      body: ListView(
        children: [
          const _SectionHeader('Principal'),
          _MoreTile(Icons.home_outlined, 'Inicio', () => goTab(0)),
          _MoreTile(Icons.receipt_long_outlined, 'Facturas', () => goTab(1)),
          _MoreTile(
            Icons.add_box_outlined,
            'Nueva factura',
            () => open(InvoicingRoutes.emit),
          ),
          _MoreTile(
            Icons.edit_note_outlined,
            'Borradores',
            () => open(DraftsRoutes.list),
          ),
          _MoreTile(Icons.people_outline, 'Clientes', () => goTab(2)),
          _MoreTile(
            Icons.inventory_2_outlined,
            'Productos y servicios',
            () => open(ProductRoutes.list),
          ),
          const _SectionHeader('Contenido'),
          _MoreTile(
            Icons.newspaper_outlined,
            'Noticias e-CF',
            () => open(NewsRoutes.list),
          ),
          _MoreTile(
            Icons.play_circle_outline,
            'Videos',
            () => open(VideoRoutes.list),
          ),
          _MoreTile(Icons.forum_outlined, 'Foro', () => open(ForumRoutes.list)),
          const _SectionHeader('Herramientas'),
          _MoreTile(
            Icons.qr_code_scanner,
            'Verificar factura (QR)',
            () => open(QrVerificationRoutes.scanner),
          ),
          _MoreTile(
            Icons.currency_exchange,
            'Tasas de cambio',
            () => open(ExchangeRatesRoutes.list),
          ),
          const _SectionHeader('Cuenta'),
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
          _MoreTile(
            Icons.person_outline,
            'Mi perfil',
            () => open(AuthRoutes.profile),
          ),
          _MoreTile(
            Icons.business_outlined,
            'Mi empresa',
            () => open(CompanyRoutes.company),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile(this.icon, this.title, this.onTap);

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      ListTile(leading: Icon(icon), title: Text(title), onTap: onTap);
}
