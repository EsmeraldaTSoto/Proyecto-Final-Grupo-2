import 'package:flutter/material.dart';

/// Imagen remota de una noticia. Si no carga, muestra un icono en su lugar.
class NewsImage extends StatelessWidget {
  const NewsImage({required this.url, required this.height, super.key});

  final String url;
  final double height;

  @override
  Widget build(BuildContext context) => Image.network(
    url,
    height: height,
    width: double.infinity,
    fit: BoxFit.cover,
    errorBuilder: (context, _, _) => Container(
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.image_not_supported_outlined)),
    ),
  );
}
