// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/videos/data/videos_repository.dart';
import 'package:billify/features/videos/domain/video_item.dart';
import 'package:billify/features/videos/presentation/video_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Listado de videos tutoriales con miniatura y reproducción.
class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  List<VideoItem> _videos = [];
  int _total = 0;
  int _page = 1;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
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
      final result = await ref.read(videosRepositoryProvider).list();
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _videos = result.videos;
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
          .read(videosRepositoryProvider)
          .list(page: nextPage);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _videos = [..._videos, ...result.videos];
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

  void _openVideo(VideoItem video) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => VideoDetailScreen(video: video)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Videos')),
      body: SafeArea(child: _buildContent()),
    );
  }

  Widget _buildContent() {
    if (_loading) return const LoadingView(message: 'Cargando videos');

    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    if (_videos.isEmpty) {
      return const Center(child: Text('No hay videos disponibles por ahora.'));
    }

    final hasMore = _videos.length < _total;

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _videos.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _videos.length) return _buildLoadMore();
          return _buildVideoCard(_videos[index]);
        },
      ),
    );
  }

  Widget _buildVideoCard(VideoItem video) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final thumb = video.thumbnailUrl;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openVideo(video),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                if (thumb != null)
                  Image.network(
                    thumb,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _placeholderThumb(scheme),
                  )
                else
                  _placeholderThumb(scheme),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                if (video.duration.isNotEmpty)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        video.duration,
                        style: textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(video.title, style: textTheme.titleMedium),
                  if (video.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      video.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium,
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

  Widget _placeholderThumb(ColorScheme scheme) {
    return Container(
      height: 180,
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      child: const Center(
        child: Icon(Icons.ondemand_video_outlined, size: 48),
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
                child: const Text('Cargar más videos'),
              ),
      ),
    );
  }
}