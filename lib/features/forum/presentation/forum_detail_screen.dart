// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/forum/data/forum_repository.dart';
import 'package:billify/features/forum/domain/forum_post.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Detalle de una pregunta del foro y formulario para responder.
class ForumDetailScreen extends ConsumerStatefulWidget {
  const ForumDetailScreen({required this.post, super.key});

  final ForumPost post;

  @override
  ConsumerState<ForumDetailScreen> createState() => _ForumDetailScreenState();
}

class _ForumDetailScreenState extends ConsumerState<ForumDetailScreen> {
  final _replyController = TextEditingController();

  ForumPost? _detail;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final detail = await ref
          .read(forumRepositoryProvider)
          .detail(widget.post.id);
      if (!mounted) return;
      setState(() => _detail = detail);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiException.from(error).message);
    }
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(forumRepositoryProvider)
          .createReply(widget.post.id, text);
      if (!mounted) return;
      _replyController.clear();
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Respuesta publicada.')),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiException.from(error).message)),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Consulta del foro')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _buildBody()),
            _buildReplyBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final error = _error;
    if (error != null) return ErrorView(message: error, onRetry: _load);

    final post = _detail;
    if (post == null) return const LoadingView();

    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final date = post.createdAt;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text(post.title, style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            date == null
                ? 'Por ${post.author}'
                : 'Por ${post.author} · ${MaterialLocalizations.of(context).formatMediumDate(date)}',
            style: textTheme.bodySmall,
          ),
          if (post.content.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(post.content, style: textTheme.bodyLarge),
          ],
          const Divider(height: 32),
          Text(
            'Respuestas (${post.replies.length})',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (post.replies.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Aún no hay respuestas. Sé el primero en responder.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final reply in post.replies) _buildReplyCard(reply),
        ],
      ),
    );
  }

  Widget _buildReplyCard(ForumReply reply) {
    final textTheme = Theme.of(context).textTheme;
    final date = reply.createdAt;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_outline, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(reply.author, style: textTheme.labelLarge),
                ),
                if (date != null)
                  Text(
                    MaterialLocalizations.of(context).formatShortDate(date),
                    style: textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(reply.content, style: textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget _buildReplyBar() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _replyController,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Escribe una respuesta…',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Enviar respuesta',
            onPressed: _sending ? null : _sendReply,
            icon: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}