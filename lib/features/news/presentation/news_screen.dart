import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/news/data/news_repository.dart';
import 'package:billify/features/news/domain/news_article.dart';
import 'package:billify/features/news/presentation/news_detail_screen.dart';
import 'package:billify/features/news/presentation/news_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lista de noticias de facturación electrónica.
class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key});

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends ConsumerState<NewsScreen> {
  List<NewsArticle> _articles = [];
  int _total = 0;
  int _page = 1;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  /// Sirve para descartar respuestas de una carga anterior.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showSpinner = true}) async {
    final requestId = ++_requestId;
    setState(() {
      _loading = showSpinner;
      _loadingMore = false;
      _error = null;
    });

    try {
      final result = await ref.read(newsRepositoryProvider).list();
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _articles = result.articles;
        _total = result.total;
        _page = 1;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final requestId = _requestId;
    setState(() => _loadingMore = true);

    try {
      final nextPage = _page + 1;
      final result = await ref
          .read(newsRepositoryProvider)
          .list(page: nextPage);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _articles = [..._articles, ...result.articles];
        _total = result.total;
        _page = nextPage;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ApiException.from(error).message)));
    }
  }

  void _openDetail(NewsArticle article) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => NewsDetailScreen(article: article)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Noticias')),
    body: SafeArea(child: _buildContent()),
  );

  Widget _buildContent() {
    if (_loading) return const LoadingView();

    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    if (_articles.isEmpty) {
      return const Center(child: Text('No hay noticias por ahora.'));
    }

    final hasMore = _articles.length < _total;

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _articles.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _articles.length) return _buildLoadMore();
          return _buildArticle(_articles[index]);
        },
      ),
    );
  }

  Widget _buildArticle(NewsArticle article) {
    final textTheme = Theme.of(context).textTheme;
    final imageUrl = article.imageUrl;
    final date = article.publishedAt;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(article),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (imageUrl != null) NewsImage(url: imageUrl, height: 160),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(article.title, style: textTheme.titleMedium),
                  if (date != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      MaterialLocalizations.of(context).formatMediumDate(date),
                      style: textTheme.bodySmall,
                    ),
                  ],
                  if (article.summary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      article.summary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadMore() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: _loadingMore
            ? const CircularProgressIndicator(semanticsLabel: 'Cargando más')
            : TextButton(
                onPressed: _loadMore,
                child: const Text('Cargar más noticias'),
              ),
      ),
    );
  }
}
