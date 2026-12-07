// Elian M. Ramirez Luciano 2019-7587
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

/// Video tutorial o informativo de GET /videos.
class VideoItem {
  const VideoItem({
    required this.id,
    required this.title,
    required this.videoUrl,
    this.description = '',
    this.thumbnailUrl,
    this.duration = '',
    this.publishedAt,
  });

  factory VideoItem.fromJson(Map<String, dynamic> json) {
    String pickString(List<String> keys) {
      for (final key in keys) {
        final value = json[key]?.toString().trim() ?? '';
        if (value.isNotEmpty && value != 'null') return value;
      }
      return '';
    }

    final url = pickString(['url', 'video_url', 'enlace', 'youtube_url']);
    final rawThumb = pickString(['miniatura', 'imagen', 'thumbnail']);
    final ytId = url.isEmpty
        ? null
        : YoutubePlayerController.convertUrlToId(url);

    // Si el API no envía miniatura y es un enlace de YouTube, usa la oficial.
    final resolvedThumb = rawThumb.isNotEmpty
        ? rawThumb
        : (ytId != null
              ? 'https://img.youtube.com/vi/$ytId/hqdefault.jpg'
              : null);

    return VideoItem(
      id: int.tryParse('${json['id']}') ?? 0,
      title: pickString(['titulo', 'title']),
      videoUrl: url,
      description: pickString(['descripcion', 'contenido', 'description']),
      thumbnailUrl: resolvedThumb,
      duration: pickString(['duracion', 'duration']),
      publishedAt: DateTime.tryParse(
        '${json['fecha'] ?? json['creado'] ?? json['created_at'] ?? ''}',
      ),
    );
  }

  final int id;
  final String title;
  final String videoUrl;
  final String description;
  final String? thumbnailUrl;
  final String duration;
  final DateTime? publishedAt;

  String? get youtubeId => videoUrl.isEmpty
      ? null
      : YoutubePlayerController.convertUrlToId(videoUrl);
}
