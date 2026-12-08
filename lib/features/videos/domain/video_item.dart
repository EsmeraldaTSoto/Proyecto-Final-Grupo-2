// Elian M. Ramirez Luciano 2019-7587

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
    final ytId = extractYoutubeId(url);

    // Si el API no envía miniatura y es un enlace de YouTube, usa la oficial.
    final resolvedThumb = rawThumb.isNotEmpty
        ? rawThumb
        : (ytId != null ? 'https://img.youtube.com/vi/$ytId/hqdefault.jpg' : null);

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

  String? get youtubeId => extractYoutubeId(videoUrl);

  /// Extrae el ID de 11 caracteres de enlaces youtube.com o youtu.be.
  static String? extractYoutubeId(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final idPattern = RegExp(r'^[a-zA-Z0-9_-]{11}$');
    if (idPattern.hasMatch(trimmed)) return trimmed;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return null;

    final host = uri.host.toLowerCase();
    String? candidate;

    if (host == 'youtu.be' || host.endsWith('.youtu.be')) {
      if (uri.pathSegments.isNotEmpty) {
        candidate = uri.pathSegments.first;
      }
    } else if (host == 'youtube.com' ||
        host.endsWith('.youtube.com') ||
        host == 'youtube-nocookie.com' ||
        host.endsWith('.youtube-nocookie.com')) {
      if (uri.path == '/watch') {
        candidate = uri.queryParameters['v'];
      } else if (uri.pathSegments.length >= 2 &&
          const {'embed', 'shorts', 'v', 'live'}
              .contains(uri.pathSegments.first)) {
        candidate = uri.pathSegments[1];
      }
    }

    if (candidate != null && idPattern.hasMatch(candidate)) {
      return candidate;
    }
    return null;
  }
}
