import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Lienzo para que el cliente firme con el dedo. Al guardar devuelve la firma
/// como PNG con fondo transparente (`Navigator.pop<Uint8List>`).
class SignatureScreen extends StatefulWidget {
  const SignatureScreen({super.key});

  @override
  State<SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends State<SignatureScreen> {
  final List<List<Offset>> _strokes = [];
  Size _canvasSize = Size.zero;
  bool _exporting = false;

  bool get _isEmpty => _strokes.every((stroke) => stroke.isEmpty);

  Future<void> _save() async {
    setState(() => _exporting = true);
    final png = await signatureToPng(_strokes, _canvasSize);
    if (!mounted) return;
    Navigator.of(context).pop(png);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Firma del cliente'),
        actions: [
          IconButton(
            tooltip: 'Borrar',
            icon: const Icon(Icons.delete_outline),
            onPressed: _isEmpty ? null : () => setState(_strokes.clear),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Firme dentro del recuadro.'),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: scheme.outline),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      _canvasSize = constraints.biggest;
                      return GestureDetector(
                        onPanStart: (details) => setState(
                          () => _strokes.add([details.localPosition]),
                        ),
                        onPanUpdate: (details) => setState(
                          () => _strokes.last.add(details.localPosition),
                        ),
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _SignaturePainter(_strokes),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isEmpty || _exporting ? null : _save,
                  icon: const Icon(Icons.check),
                  label: const Text('Guardar firma'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dibuja los trazos en un PNG transparente del tamaño del lienzo.
Future<Uint8List> signatureToPng(List<List<Offset>> strokes, Size size) async {
  final recorder = ui.PictureRecorder();
  _SignaturePainter(strokes).paint(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(
    size.width.ceil().clamp(1, 4000),
    size.height.ceil().clamp(1, 4000),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.strokes);

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      // Tinta negra fija: la firma se ve igual en el PDF en modo claro u oscuro.
      ..color = Colors.black
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.5, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (final point in stroke.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_SignaturePainter oldDelegate) => true;
}
