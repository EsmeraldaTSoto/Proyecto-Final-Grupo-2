// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/features/videos/domain/video_item.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

/// Reproducción y detalle de un video.
class VideoDetailScreen extends StatefulWidget {
  const VideoDetailScreen({required this.video, super.key});

  final VideoItem video;

  @override
  State<VideoDetailScreen> createState() => _VideoDetailScreenState();
}

class _VideoDetailScreenState extends State<VideoDetailScreen> {
  YoutubePlayerController? _controller;

  @override
  void initState() {
    super.initState();
    final videoId = widget.video.youtubeId;
    if (videoId != null) {
      _controller = YoutubePlayerController(
        initialVideoId: videoId,
        flags: const YoutubePlayerFlags(autoPlay: false),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(widget.video.videoUrl);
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
      const SnackBar(content: Text('No se pudo abrir el enlace del video.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final textTheme = Theme.of(context).textTheme;
    final date = video.publishedAt;
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(title: const Text('Reproducir video')),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (controller != null)
                YoutubePlayer(
                  controller: controller,
                  showVideoProgressIndicator: true,
                )
              else
                _buildFallbackBanner(context),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(video.title, style: textTheme.headlineSmall),
                    if (date != null || video.duration.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        [
                          if (date != null)
                            MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(date),
                          if (video.duration.isNotEmpty) video.duration,
                        ].join(' · '),
                        style: textTheme.bodySmall,
                      ),
                    ],
                    if (video.description.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(video.description, style: textTheme.bodyLarge),
                    ],
                    if (video.videoUrl.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: _openExternal,
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Abrir video externamente'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackBanner(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 200,
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: FilledButton.icon(
          onPressed: widget.video.videoUrl.isEmpty ? null : _openExternal,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Ver video'),
        ),
      ),
    );
  }
}