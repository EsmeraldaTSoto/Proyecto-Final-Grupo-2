// Elian M. Ramirez Luciano 2019-7587
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/validators.dart';
import 'package:billify/features/forum/data/forum_repository.dart';
import 'package:billify/features/forum/domain/forum_post.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Formulario para publicar una nueva pregunta en el foro.
class ForumFormScreen extends ConsumerStatefulWidget {
  const ForumFormScreen({super.key});

  @override
  ConsumerState<ForumFormScreen> createState() => _ForumFormScreenState();
}

class _ForumFormScreenState extends ConsumerState<ForumFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();

  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(forumRepositoryProvider)
          .createPost(
            ForumPostInput(
              title: _titleController.text,
              content: _contentController.text,
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiException.from(error).message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva pregunta')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      Validators.notEmpty(value, 'El título es obligatorio.'),
                  decoration: const InputDecoration(
                    labelText: 'Título de la pregunta',
                    hintText: 'Ej. ¿Cómo anular un e-CF tipo 31?',
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _contentController,
                  maxLines: 5,
                  validator: (value) => Validators.notEmpty(
                    value,
                    'Describe tu consulta para la comunidad.',
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Detalle de la consulta',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Publicando…' : 'Publicar pregunta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}