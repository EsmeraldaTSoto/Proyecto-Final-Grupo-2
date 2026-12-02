// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/auth/auth_providers.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/auth/presentation/auth_validators.dart';
import 'package:billify/features/auth/presentation/auth_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class RecoverPasswordScreen extends ConsumerStatefulWidget {
  const RecoverPasswordScreen({super.key});

  @override
  ConsumerState<RecoverPasswordScreen> createState() =>
      _RecoverPasswordScreenState();
}

class _RecoverPasswordScreenState extends ConsumerState<RecoverPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correo = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _temporaryKey;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final key = await ref
          .read(authRepositoryProvider)
          .resetPassword(_correo.text.trim());
      if (mounted) setState(() => _temporaryKey = key);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo generar la clave temporal.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copy(String key) async {
    await Clipboard.setData(ClipboardData(text: key));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Clave copiada.')));
  }

  @override
  Widget build(BuildContext context) {
    final key = _temporaryKey;
    if (key != null) return _buildResult(context, key);

    return AuthFormLayout(
      title: 'Recuperar clave',
      subtitle: 'Te daremos una clave temporal para volver a entrar.',
      showBack: true,
      children: [
        Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ErrorBanner(message: _error),
              TextFormField(
                controller: _correo,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                validator: AuthValidators.email,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Correo',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              LoadingButton(
                label: 'Generar clave temporal',
                loading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResult(BuildContext context, String key) {
    final theme = Theme.of(context);
    return AuthFormLayout(
      title: 'Tu clave temporal',
      subtitle:
      'Dura 1 hora y se puede usar una sola vez. Al entrar con ella te '
          'pediremos crear una clave nueva.',
      showBack: true,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    key,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar',
                  icon: const Icon(Icons.copy),
                  onPressed: () => _copy(key),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.go(AuthRoutes.login),
          child: const Text('Ir a iniciar sesión'),
        ),
      ],
    );
  }
}
