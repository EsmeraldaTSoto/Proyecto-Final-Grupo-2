// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/features/qr_verification/presentation/qr_scanner_screen.dart';
import 'package:go_router/go_router.dart';

abstract final class QrVerificationRoutes {
  static const String scanner = '/verificar-qr';
}

/// Rutas del módulo de verificación QR, para agregar al `GoRouter` de la app.
List<RouteBase> qrVerificationRoutes() => [
  GoRoute(
    path: QrVerificationRoutes.scanner,
    builder: (_, _) => const QrScannerScreen(),
  ),
];