// Elian M. Ramirez Luciano 2019-7587

/// Respuesta dentro de una pregunta del foro.
class ForumReply {
  const ForumReply({
    required this.id,
    required this.content,
    this.author = 'Usuario',
    this.createdAt,
  });

  factory ForumReply.fromJson(Map<String, dynamic> json) {
    return ForumReply(
      id: int.tryParse('${json['id']}') ?? 0,
      content:
          json['contenido']?.toString() ??
          json['respuesta']?.toString() ??
          '',
      author: _parseAuthor(json),
      createdAt: DateTime.tryParse(
        '${json['creado'] ?? json['fecha'] ?? json['created_at'] ?? ''}',
      ),
    );
  }

  final int id;
  final String content;
  final String author;
  final DateTime? createdAt;
}

/// Pregunta o tema del foro (GET /foro/preguntas y GET /foro/preguntas/{id}).
class ForumPost {
  const ForumPost({
    required this.id,
    required this.title,
    this.content = '',
    this.author = 'Usuario',
    this.createdAt,
    this.repliesCount = 0,
    this.replies = const [],
  });

  factory ForumPost.fromJson(Map<String, dynamic> json) {
    final rawReplies = json['respuestas'];
    final parsedReplies = rawReplies is List
        ? [
            for (final item in rawReplies)
              if (item is Map<String, dynamic>) ForumReply.fromJson(item),
          ]
        : const <ForumReply>[];

    final count =
        int.tryParse(
          '${json['total_respuestas'] ?? json['respuestas_count'] ?? ''}',
        ) ??
        parsedReplies.length;

    return ForumPost(
      id: int.tryParse('${json['id']}') ?? 0,
      title: json['titulo']?.toString() ?? '',
      content:
          json['contenido']?.toString() ??
          json['descripcion']?.toString() ??
          '',
      author: _parseAuthor(json),
      createdAt: DateTime.tryParse(
        '${json['creado'] ?? json['fecha'] ?? json['created_at'] ?? ''}',
      ),
      repliesCount: count,
      replies: parsedReplies,
    );
  }

  final int id;
  final String title;
  final String content;
  final String author;
  final DateTime? createdAt;
  final int repliesCount;
  final List<ForumReply> replies;

  ForumPost copyWith({List<ForumReply>? replies, int? repliesCount}) {
    return ForumPost(
      id: id,
      title: title,
      content: content,
      author: author,
      createdAt: createdAt,
      repliesCount: repliesCount ?? this.repliesCount,
      replies: replies ?? this.replies,
    );
  }
}

/// Datos enviados en POST /foro/preguntas.
class ForumPostInput {
  const ForumPostInput({required this.title, required this.content});

  final String title;
  final String content;

  Map<String, dynamic> toJson() => {
    'titulo': title.trim(),
    'contenido': content.trim(),
  };
}

String _parseAuthor(Map<String, dynamic> json) {
  final user = json['usuario'];
  if (user is Map<String, dynamic>) {
    final name = user['nombre']?.toString().trim() ?? '';
    if (name.isNotEmpty) return name;
  }
  final direct =
      json['autor'] ??
      json['usuario_nombre'] ??
      json['nombre_usuario'] ??
      (user is String ? user : null);
  final text = direct?.toString().trim() ?? '';
  return text.isEmpty ? 'Usuario' : text;
}