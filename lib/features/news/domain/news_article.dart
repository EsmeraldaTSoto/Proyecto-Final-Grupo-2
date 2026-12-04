/// Noticia de GET /noticias. El campo [content] solo llega en el detalle
/// (GET /noticias/{id}).
class NewsArticle {
  const NewsArticle({
    required this.id,
    required this.title,
    this.summary = '',
    this.content = '',
    this.imageUrl,
    this.sourceUrl,
    this.publishedAt,
  });

  factory NewsArticle.fromJson(Map<String, dynamic> json) {
    String? optional(String key) {
      final value = json[key]?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    return NewsArticle(
      id: int.tryParse('${json['id']}') ?? 0,
      title: json['titulo']?.toString() ?? '',
      summary: json['descripcion']?.toString() ?? '',
      content: json['contenido']?.toString() ?? '',
      imageUrl: optional('imagen'),
      sourceUrl: optional('url'),
      publishedAt: DateTime.tryParse('${json['fecha']}'),
    );
  }

  final int id;
  final String title;
  final String summary;
  final String content;
  final String? imageUrl;
  final String? sourceUrl;
  final DateTime? publishedAt;
}
