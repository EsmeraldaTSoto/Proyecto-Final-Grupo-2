// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/features/auth/auth_providers.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/auth/presentation/auth_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:billify/core/utils/validators.dart';

/// Pantalla de inicio de sesión (correo y clave).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  /// Mensaje de error del API o de red que se muestra arriba del formulario.
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Valida el formulario, inicia sesión y guarda el token.
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .login(email: _email.text.trim(), password: _password.text);
      // Primero la bandera, ya guardada en el teléfono: si la app se cierra
      // justo después de entrar, sigue obligando a cambiar la clave.
      await ref
          .read(mustChangePasswordProvider.notifier)
          .set(value: result.mustChangePassword);
      // Al cambiar la sesión, el router redirige solo al inicio.
      await ref.read(sessionProvider.notifier).signIn(result.token);
      if (!mounted) return;
      // Con clave temporal se va directo a crear una clave nueva.
      if (result.mustChangePassword) context.go(AuthRoutes.changePassword);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo iniciar sesión. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFormLayout(
      title: 'Iniciar sesión',
      subtitle: 'Entra con tu correo y tu clave.',
      children: [
        Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          // Permite que el teléfono ofrezca guardar y autocompletar la clave.
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ErrorBanner(message: _error),
                // El borde viene de `AppTheme`, no hace falta repetirlo.
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: Validators.email,
                  decoration: const InputDecoration(labelText: 'Correo'),
                ),
                const SizedBox(height: 16),
                PasswordField(
                  controller: _password,
                  label: 'Clave',
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  validator: (v) =>
                      Validators.notEmpty(v, 'La clave es obligatoria.'),
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 24),
                LoadingButton(
                  label: 'Entrar',
                  loading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Los enlaces se deshabilitan mientras se envía el formulario.
        TextButton(
          onPressed: _loading ? null : () => context.push(AuthRoutes.recover),
          child: const Text('¿Olvidaste tu clave?'),
        ),
        TextButton(
          onPressed: _loading ? null : () => context.push(AuthRoutes.register),
          child: const Text('Crear cuenta'),
        ),
      ],
    );
  }
}
