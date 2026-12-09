import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Visor de PDF dentro de la app. Android (PdfRenderer, en MainActivity)
/// convierte cada página en imagen; aquí se muestran con zoom.
class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    required this.title,
    required this.bytes,
    this.onShare,
    super.key,
  });

  final String title;
  final Uint8List bytes;
  final VoidCallback? onShare;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  static const _channel = MethodChannel('billify/pdf');

  late final Future<List<Uint8List>> _pages = _render();

  Future<List<Uint8List>> _render() async {
    final pages = await _channel.invokeListMethod<Uint8List>('renderPages', {
      'bytes': widget.bytes,
      'width': 1240,
    });
    return pages ?? const [];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        if (widget.onShare != null)
          IconButton(
            tooltip: 'Compartir',
            icon: const Icon(Icons.share_outlined),
            onPressed: widget.onShare,
          ),
      ],
    ),
    body: FutureBuilder<List<Uint8List>>(
      future: _pages,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('No se pudo mostrar el PDF.'));
        }
        final pages = snapshot.data;
        if (pages == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return InteractiveViewer(
          maxScale: 5,
          child: ListView.separated(
            padding: const EdgeInsets.all(8),
            itemCount: pages.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) => Image.memory(pages[index]),
          ),
        );
      },
    ),
  );
}
