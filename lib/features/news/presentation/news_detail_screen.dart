import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/news/data/news_repository.dart';
import 'package:billify/features/news/domain/news_article.dart';
import 'package:billify/features/news/presentation/news_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Contenido completo de una noticia.
class NewsDetailScreen extends ConsumerStatefulWidget {
  const NewsDetailScreen({required this.article, super.key});

  /// La noticia tal como vino en la lista, todavía sin contenido.
  final NewsArticle article;

  @override
  ConsumerState<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends ConsumerState<NewsDetailScreen> {
  NewsArticle? _detail;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final detail = await ref
          .read(newsRepositoryProvider)
          .detail(widget.article.id);
      if (!mounted) return;
      setState(() => _detail = detail);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiException.from(error).message);
    }
  }

  Future<void> _openSource(String url) async {
    final uri = Uri.tryParse(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo abrir el enlace.')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Noticia')),
    body: SafeArea(child: _buildContent()),
  );

  Widget _buildContent() {
    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    final detail = _detail;
    if (detail == null) return const LoadingView();

    final textTheme = Theme.of(context).textTheme;
    final imageUrl = detail.imageUrl;
    final sourceUrl = detail.sourceUrl;
    final date = detail.publishedAt;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (imageUrl != null) NewsImage(url: imageUrl, height: 220),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.title, style: textTheme.headlineSmall),
                if (date != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    MaterialLocalizations.of(context).formatMediumDate(date),
                    style: textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  detail.content.isNotEmpty ? detail.content : detail.summary,
                  style: textTheme.bodyLarge,
                ),
                if (sourceUrl != null) ...[
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => _openSource(sourceUrl),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Ver en la fuente'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
