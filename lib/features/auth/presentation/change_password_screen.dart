// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/auth/auth_providers.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/auth/presentation/auth_validators.dart';
import 'package:billify/features/auth/presentation/auth_widgets.dart';
import 'package:billify/features/auth/session_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:billify/core/utils/validators.dart';

/// Cambiar clave. Si el usuario entró con una clave temporal
/// (`mustChangePasswordProvider`), es obligatorio: no pide la clave actual y
/// no se puede salir sin cambiarla (solo cerrar sesión).
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool forced}) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: forced ? null : _currentPassword.text,
            newPassword: _newPassword.text,
          );
      await ref.read(mustChangePasswordProvider.notifier).set(value: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Clave actualizada.')));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AuthRoutes.afterAuth);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo cambiar la clave. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final forced = ref.watch(mustChangePasswordProvider);
    return PopScope(
      canPop: !forced,
      child: AuthFormLayout(
        title: forced ? 'Crea una clave nueva' : 'Cambiar clave',
        subtitle: forced
            ? 'Entraste con una clave temporal. Debes crear una clave nueva '
                  'para continuar.'
            : null,
        showBack: !forced,
        children: [
          Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ErrorBanner(message: _error),
                if (!forced) ...[
                  PasswordField(
                    controller: _currentPassword,
                    label: 'Clave actual',
                    textInputAction: TextInputAction.next,
                    validator: (v) => Validators.notEmpty(
                      v,
                      'La clave actual es obligatoria.',
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                PasswordField(
                  controller: _newPassword,
                  label: 'Clave nueva (mínimo 6 caracteres)',
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      AuthValidators.password(v, 'La clave nueva'),
                ),
                const SizedBox(height: 16),
                PasswordField(
                  controller: _confirmPassword,
                  label: 'Confirmar clave nueva',
                  textInputAction: TextInputAction.done,
                  validator: AuthValidators.confirm(() => _newPassword.text),
                  onSubmitted: () => _submit(forced: forced),
                ),
                const SizedBox(height: 24),
                LoadingButton(
                  label: 'Guardar clave',
                  loading: _loading,
                  onPressed: () => _submit(forced: forced),
                ),
              ],
            ),
          ),
          if (forced) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _loading ? null : () => signOutEverywhere(ref),
              child: const Text('Cerrar sesión'),
            ),
          ],
        ],
      ),
    );
  }
}
