// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/qr_verification/data/qr_verification_repository.dart';
import 'package:billify/features/qr_verification/presentation/qr_verification_result_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Escáner de cámara y validación manual de códigos QR de facturas.
class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _manualController = TextEditingController();

  bool _processing = false;
  bool _torchOn = false;
  String? _lastScanned;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _verifyCode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _processing) return;

    setState(() {
      _processing = true;
      _lastScanned = code;
    });

    try {
      final result = await ref
          .read(qrVerificationRepositoryProvider)
          .verify(code);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => QrVerificationResultScreen(result: result),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiException.from(error).message)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
          _lastScanned = null;
        });
      }
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _scannerController.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {
      // Ignora si el dispositivo o emulador no tiene flash.
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verificar factura QR'),
        actions: [
          IconButton(
            tooltip: 'Linterna',
            onPressed: _toggleTorch,
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
          ),
          IconButton(
            tooltip: 'Cambiar cámara',
            onPressed: () => _scannerController.switchCamera(),
            icon: const Icon(Icons.cameraswitch_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  MobileScanner(
                    controller: _scannerController,
                    errorBuilder: (context, error) => Container(
                      color: scheme.surfaceContainerHighest,
                      padding: const EdgeInsets.all(24),
                      child: const Center(
                        child: Text(
                          'No se pudo iniciar la cámara. Puedes validar el e-NCF o enlace manualmente abajo.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    onDetect: (capture) {
                      if (_processing) return;
                      final raw = capture.barcodes.isNotEmpty
                          ? capture.barcodes.first.rawValue
                          : null;
                      if (raw != null && raw.trim() != _lastScanned) {
                        _verifyCode(raw);
                      }
                    },
                  ),
                  Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      border: Border.all(color: scheme.primary, width: 3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  if (_processing)
                    Container(
                      color: Colors.black54,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Apunta la cámara al código QR de la factura o ingresa el código manualmente:',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: _verifyCode,
                          decoration: const InputDecoration(
                            labelText: 'e-NCF, ID o URL del QR',
                            hintText: 'Ej. E310000000001',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _processing
                            ? null
                            : () => _verifyCode(_manualController.text),
                        child: const Text('Validar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
