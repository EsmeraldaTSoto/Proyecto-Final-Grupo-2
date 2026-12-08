import 'package:billify/core/router/app_router.dart';
import 'package:billify/core/theme/app_theme.dart';
import 'package:billify/core/theme/theme_mode.dart';
import 'package:billify/features/auth/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  // La bandera ya está leída cuando el splash termina de leer el token: así
  // no se ve el inicio un instante antes de ir a cambiar la clave.
  final container = ProviderContainer();
  await Future.wait([
    container.read(mustChangePasswordProvider.notifier).ready,
    container.read(themeModeProvider.notifier).ready,
  ]);
  runApp(
    UncontrolledProviderScope(container: container, child: const BillifyApp()),
  );
}

class BillifyApp extends ConsumerWidget {
  const BillifyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Billify',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: ref.watch(themeModeProvider),
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: ref.watch(routerProvider),
  );
}
