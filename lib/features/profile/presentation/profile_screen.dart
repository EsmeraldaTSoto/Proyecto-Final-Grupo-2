// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/auth/auth_providers.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:billify/features/auth/domain/auth_models.dart';
import 'package:billify/features/auth/session_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:billify/features/company/company_routes.dart';

/// Perfil: datos del usuario, foto (cámara o galería), cambiar clave y
/// cerrar sesión.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _picker = ImagePicker();

  /// `true` mientras se sube o se borra la foto: bloquea los botones y
  /// muestra el indicador de carga sobre el avatar.
  bool _busy = false;

  /// Se actualiza al cambiar la foto para forzar que se vuelva a descargar.
  int _photoVersion = 0;

  /// Muestra un mensaje corto abajo, solo si la pantalla sigue abierta.
  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Devuelve la URL de la foto con un parámetro `v` que cambia cada vez que
  /// se sube una nueva, para que Flutter no muestre la anterior en caché.
  String? _photoUrl(String? url) {
    if (url == null) return null;
    if (_photoVersion == 0) return url;
    return '$url${url.contains('?') ? '&' : '?'}v=$_photoVersion';
  }

  /// Pregunta si la foto viene de la cámara o de la galería y la sube.
  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    // Si cerró el menú sin elegir, o salió de la pantalla, no se hace nada.
    if (source == null || !mounted) return;
    await _pickAndUpload(source);
  }

  /// Toma la imagen de [source], la reduce y la sube al API.
  Future<void> _pickAndUpload(ImageSource source) async {
    setState(() => _busy = true);
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 85,
      );
      // Canceló la selección: no hay nada que subir.
      if (picked == null) return;
      await ref.read(profileRepositoryProvider).uploadPhoto(picked.path);
      _photoVersion = DateTime.now().millisecondsSinceEpoch;
      // Vuelve a pedir el usuario para que traiga la nueva `foto_url`.
      ref.invalidate(currentUserProvider);
      _snack('Foto actualizada.');
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo obtener o subir la foto. Revisa los permisos.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Borra la foto en el servidor y refresca el perfil.
  Future<void> _deletePhoto() async {
    setState(() => _busy = true);
    try {
      await ref.read(profileRepositoryProvider).deletePhoto();
      ref.invalidate(currentUserProvider);
      _snack('Foto eliminada.');
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo eliminar la foto.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Pide confirmación antes de quitar la foto.
  Future<void> _confirmDeletePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitar foto'),
        content: const Text('¿Seguro que quieres quitar tu foto de perfil?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _deletePhoto();
  }

  /// Pide confirmación y cierra la sesión. El router lleva solo al login
  /// cuando la sesión queda como no autenticada.
  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Seguro que quieres cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await signOutEverywhere(ref);
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mi perfil')),
      body: SafeArea(
        child: userAsync.when(
          // Vistas compartidas del core.
          loading: () => const LoadingView(),
          error: (error, _) => ErrorView(
            // `ApiException.from` convierte cualquier error en un mensaje
            // claro para el usuario.
            message: ApiException.from(error).message,
            onRetry: () => ref.invalidate(currentUserProvider),
          ),
          data: _buildContent,
        ),
      ),
    );
  }

  /// Contenido del perfil cuando el usuario ya cargó.
  Widget _buildContent(AppUser user) {
    final theme = Theme.of(context);
    final photo = _photoUrl(user.photoUrl);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        // Avatar con el indicador de carga encima mientras se sube la foto.
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircleAvatar(
                radius: 56,
                backgroundImage: photo == null ? null : NetworkImage(photo),
                child: photo == null
                    ? const Icon(Icons.person, size: 56)
                    : null,
              ),
              if (_busy) const CircularProgressIndicator(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Acciones de la foto: "Quitar" solo aparece si ya hay una.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton.icon(
              onPressed: _busy ? null : _choosePhoto,
              icon: const Icon(Icons.photo_camera),
              label: Text(photo == null ? 'Agregar foto' : 'Cambiar foto'),
            ),
            if (photo != null)
              TextButton.icon(
                onPressed: _busy ? null : _confirmDeletePhoto,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Quitar'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          user.fullName,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          user.email,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Cambiar clave'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(AuthRoutes.changePassword),
        ),
        ListTile(
          leading: const Icon(Icons.business_outlined),
          title: const Text('Mi empresa'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(CompanyRoutes.company),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Cerrar sesión'),
          onTap: _busy ? null : _confirmLogout,
        ),
      ],
    );
  }
}
