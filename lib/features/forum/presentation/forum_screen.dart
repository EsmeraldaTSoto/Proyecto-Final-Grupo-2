// Elian M. Ramirez Luciano 2019-7587
import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/forum/data/forum_repository.dart';
import 'package:billify/features/forum/domain/forum_post.dart';
import 'package:billify/features/forum/presentation/forum_detail_screen.dart';
import 'package:billify/features/forum/presentation/forum_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Listado de preguntas y respuestas del foro de la comunidad.
class ForumScreen extends ConsumerStatefulWidget {
  const ForumScreen({super.key});

  @override
  ConsumerState<ForumScreen> createState() => _ForumScreenState();
}

class _ForumScreenState extends ConsumerState<ForumScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<ForumPost> _posts = [];
  int _total = 0;
  int _page = 1;
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool showSpinner = true}) async {
    final requestId = ++_requestId;
    setState(() {
      _loading = showSpinner;
      _loadingMore = false;
      _error = null;
    });

    try {
      final result = await ref
          .read(forumRepositoryProvider)
          .list(query: _query);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _posts = result.posts;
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
          .read(forumRepositoryProvider)
          .list(query: _query, page: nextPage);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _posts = [..._posts, ...result.posts];
        _total = result.total;
        _page = nextPage;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiException.from(error).message)),
      );
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final query = value.trim();
      if (query == _query) return;
      _query = query;
      _load();
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  Future<void> _openForm() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ForumFormScreen()),
    );
    if (created != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pregunta publicada.')),
    );
    await _load();
  }

  Future<void> _openDetail(ForumPost post) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ForumDetailScreen(post: post)),
    );
    if (!mounted) return;
    await _load(showSpinner: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Foro')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Nueva pregunta'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Buscar preguntas en el foro',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) return const LoadingView(message: 'Cargando foro');

    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    if (_posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _query.isEmpty
                ? 'Aún no hay preguntas publicadas en el foro.'
                : 'No hay resultados para "$_query".',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final hasMore = _posts.length < _total;

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        itemCount: _posts.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _posts.length) return _buildLoadMore();
          return _buildPostCard(_posts[index]);
        },
      ),
    );
  }

  Widget _buildPostCard(ForumPost post) {
    final textTheme = Theme.of(context).textTheme;
    final date = post.createdAt;
    final meta = [
      post.author,
      if (date != null) MaterialLocalizations.of(context).formatShortDate(date),
      '${post.repliesCount} ${post.repliesCount == 1 ? 'respuesta' : 'respuestas'}',
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openDetail(post),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(post.title, style: textTheme.titleMedium),
              if (post.content.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  post.content,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 10),
              Text(meta, style: textTheme.bodySmall),
            ],
          ),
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
                child: const Text('Cargar más preguntas'),
              ),
      ),
    );
  }
}