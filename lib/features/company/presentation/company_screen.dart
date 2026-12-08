// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/validators.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/auth/presentation/auth_widgets.dart';
import 'package:billify/features/company/company_providers.dart';
import 'package:billify/features/company/domain/company.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Mi empresa: los datos y el logo que el API imprime en el encabezado de las
/// facturas y las proformas (PDF).
///
/// Esta pantalla solo carga los datos y muestra la carga o el error con las
/// vistas compartidas del core. El formulario vive en [_CompanyForm].
class CompanyScreen extends ConsumerWidget {
  const CompanyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companyAsync = ref.watch(companyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mi empresa')),
      body: SafeArea(
        child: companyAsync.when(
          loading: () => const LoadingView(),
          error: (error, _) => ErrorView(
            message: ApiException.from(error).message,
            onRetry: () => ref.invalidate(companyProvider),
          ),
          data: (company) => _CompanyForm(initial: company),
        ),
      ),
    );
  }
}

/// Formulario de la empresa. Guarda su propia copia de los datos para no
/// perder lo que el usuario escribe si la pantalla se reconstruye.
class _CompanyForm extends ConsumerStatefulWidget {
  const _CompanyForm({required this.initial});

  final Company initial;

  @override
  ConsumerState<_CompanyForm> createState() => _CompanyFormState();
}

class _CompanyFormState extends ConsumerState<_CompanyForm> {
  static final RegExp _phonePattern = RegExp(r'^[0-9+()\s-]{7,20}$');

  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  final _name = TextEditingController();
  final _tradeName = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _website = TextEditingController();

  /// Última versión de la empresa que devolvió el API. Se usa para el logo,
  /// el RNC y el aviso de "sin configurar"; los textos del formulario viven
  /// en los controladores.
  late Company _company;

  bool _saving = false;
  bool _logoBusy = false;

  /// Mensaje de error del API o de red que se muestra arriba del formulario.
  String? _error;

  /// Cambia al subir un logo nuevo para obligar a descargarlo otra vez.
  int _logoVersion = 0;

  bool get _busy => _saving || _logoBusy;

  @override
  void initState() {
    super.initState();
    _company = widget.initial;
    _fill(_company);
  }

  @override
  void dispose() {
    _name.dispose();
    _tradeName.dispose();
    _address.dispose();
    _phone.dispose();
    _email.dispose();
    _website.dispose();
    super.dispose();
  }

  /// Copia los datos de [company] a los campos del formulario.
  void _fill(Company company) {
    _name.text = company.name;
    _tradeName.text = company.tradeName;
    _address.text = company.address;
    _phone.text = company.phone;
    _email.text = company.email;
    _website.text = company.website;
  }

  /// Muestra un mensaje corto abajo, solo si la pantalla sigue abierta.
  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // datos

  /// Valida el formulario y guarda los datos en el API.
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(companyRepositoryProvider)
          .save(
            name: _name.text.trim(),
            tradeName: _tradeName.text.trim(),
            address: _address.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
            website: _normalizeWebsite(_website.text),
          );
      if (!mounted) return;
      // Se muestran los datos tal como los guardó el API (ya normalizados).
      _fill(saved);
      setState(() => _company = saved);
      _snack('Datos de la empresa guardados.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudieron guardar los datos. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Pide confirmación y vuelve a imprimir el nombre y correo del usuario.
  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restablecer datos'),
        content: const Text(
          'Se borrarán los datos de la empresa y en tus facturas se imprimirá '
          'tu nombre y tu correo. El logo se conserva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final fresh = await ref.read(companyRepositoryProvider).reset();
      if (!mounted) return;
      _fill(fresh);
      setState(() => _company = fresh);
      _snack('Datos restablecidos.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo restablecer. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // logo

  /// Pregunta si el logo viene de la cámara o de la galería y lo sube.
  Future<void> _chooseLogo() async {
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
    await _pickAndUploadLogo(source);
  }

  /// Toma la imagen de [source] y la sube. El API la reduce a 400 px.
  Future<void> _pickAndUploadLogo(ImageSource source) async {
    setState(() {
      _logoBusy = true;
      _error = null;
    });
    try {
      // Solo se limita el ancho: no se fuerza la calidad para no perder la
      // transparencia de los logos PNG.
      final picked = await _picker.pickImage(source: source, maxWidth: 1024);
      // Canceló la selección: no hay nada que subir.
      if (picked == null) return;
      final repository = ref.read(companyRepositoryProvider);
      await repository.uploadLogo(picked.path);
      // Se vuelve a pedir la empresa para saber el estado real del logo.
      final fresh = await repository.fetch();
      if (!mounted) return;
      setState(() {
        _company = fresh;
        _logoVersion = DateTime.now().millisecondsSinceEpoch;
      });
      _snack('Logo actualizado.');
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo obtener o subir el logo. Revisa los permisos.');
    } finally {
      if (mounted) setState(() => _logoBusy = false);
    }
  }

  /// Pide confirmación antes de quitar el logo.
  Future<void> _confirmDeleteLogo() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitar logo'),
        content: const Text(
          '¿Seguro que quieres quitar tu logo? Se usará el logo por defecto.',
        ),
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

    setState(() => _logoBusy = true);
    try {
      final repository = ref.read(companyRepositoryProvider);
      await repository.deleteLogo();
      final fresh = await repository.fetch();
      if (!mounted) return;
      setState(() => _company = fresh);
      _snack('Logo eliminado.');
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo quitar el logo.');
    } finally {
      if (mounted) setState(() => _logoBusy = false);
    }
  }

  /// URL del logo que se muestra: el propio (con versión para evitar la
  /// caché) o, si no hay, el logo por defecto. `null` si ninguna es válida.
  String? _previewUrl() {
    final own = _company.logoUrl;
    if (own != null && _isHttpUrl(own)) {
      if (_logoVersion == 0) return own;
      return '$own${own.contains('?') ? '&' : '?'}v=$_logoVersion';
    }
    final fallback = _company.defaultLogoUrl;
    return _isHttpUrl(fallback) ? fallback : null;
  }

  static bool _isHttpUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  // validación

  String? _validateName(String? value) {
    final empty = Validators.notEmpty(value, 'La razón social es obligatoria.');
    if (empty != null) return empty;
    return value!.trim().length < 2 ? 'Escribe al menos 2 caracteres.' : null;
  }

  String? _validatePhone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return _phonePattern.hasMatch(text) ? null : 'Escribe un teléfono válido.';
  }

  String? _validateWebsite(String? value) {
    final text = _normalizeWebsite(value ?? '');
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    final valid =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.contains('.');
    return valid ? null : 'Escribe una dirección web válida.';
  }

  // vista

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (!_company.configured) ...[
          const _InfoCard(
            icon: Icons.info_outline,
            text:
                'Aún no configuras tu empresa. Mientras tanto, tus facturas '
                'imprimen tu nombre y tu correo con el logo por defecto.',
          ),
          const SizedBox(height: 16),
        ],
        _buildLogoSection(theme),
        const SizedBox(height: 24),
        ErrorBanner(message: _error),
        Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // El borde de los campos viene de `AppTheme`.
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                validator: _validateName,
                decoration: const InputDecoration(labelText: 'Razón social'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _tradeName,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                decoration: const InputDecoration(
                  labelText: 'Nombre comercial (opcional)',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                minLines: 1,
                maxLines: 3,
                inputFormatters: [LengthLimitingTextInputFormatter(250)],
                decoration: const InputDecoration(
                  labelText: 'Dirección (opcional)',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\s-]')),
                  LengthLimitingTextInputFormatter(15),
                ],
                validator: _validatePhone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono (opcional)',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: (v) => Validators.email(v, optional: true),
                decoration: const InputDecoration(
                  labelText: 'Correo (opcional)',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _website,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                validator: _validateWebsite,
                onFieldSubmitted: (_) => _save(),
                decoration: const InputDecoration(
                  labelText: 'Sitio web (opcional)',
                ),
              ),
            ],
          ),
        ),
        // El RNC que se imprime lo fija el API: solo se muestra.
        if (_company.printedRnc.isNotEmpty) ...[
          const SizedBox(height: 16),
          _InfoCard(
            icon: Icons.badge_outlined,
            text:
                'RNC que se imprime: ${_company.printedRnc}. Es el de la '
                'empresa de pruebas del curso y no se puede cambiar.',
          ),
        ],
        const SizedBox(height: 24),
        LoadingButton(
          label: 'Guardar cambios',
          loading: _saving,
          onPressed: _save,
        ),
        // Solo tiene sentido restablecer si ya hay datos guardados.
        if (_company.configured) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : _confirmReset,
            child: const Text('Restablecer datos'),
          ),
        ],
      ],
    );
  }

  /// Vista previa del logo con los botones para cambiarlo o quitarlo.
  Widget _buildLogoSection(ThemeData theme) {
    final scheme = theme.colorScheme;
    final url = _previewUrl();
    const fallbackIcon = Icon(Icons.business, size: 48);
    return Column(
      children: [
        Container(
          width: 120,
          height: 120,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (url == null)
                fallbackIcon
              else
                Image.network(
                  url,
                  fit: BoxFit.contain,
                  width: 120,
                  height: 120,
                  errorBuilder: (_, _, _) => fallbackIcon,
                ),
              if (_logoBusy) const CircularProgressIndicator(),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _company.hasOwnLogo
              ? 'Este logo aparece en el encabezado de tus facturas.'
              : 'Se usa el logo por defecto. Sube el de tu empresa.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton.icon(
              onPressed: _busy ? null : _chooseLogo,
              icon: const Icon(Icons.photo_camera),
              label: Text(
                _company.hasOwnLogo ? 'Cambiar logo' : 'Agregar logo',
              ),
            ),
            if (_company.hasOwnLogo)
              TextButton.icon(
                onPressed: _busy ? null : _confirmDeleteLogo,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Quitar'),
              ),
          ],
        ),
      ],
    );
  }
}

/// Agrega `https://` si el usuario escribió el sitio web sin esquema.
String _normalizeWebsite(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  return text.contains('://') ? text : 'https://$text';
}

/// Aviso con icono, con los colores del tema (sirve en modo claro y oscuro).
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: scheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
