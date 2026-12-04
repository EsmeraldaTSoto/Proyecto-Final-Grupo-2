// Esmeralda Soto 2024-1861
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda si el usuario debe cambiar la clave (entró con una clave temporal).
/// Es una interfaz para poder sustituirla por una versión en memoria en las
/// pruebas, igual que `TokenStorage`.
abstract class MustChangePasswordStorage {
  Future<bool> read();

  /// `true` guarda la bandera; `false` la borra.
  Future<void> write({required bool value});
}

/// Implementación segura sobre `flutter_secure_storage`.
class SecureMustChangePasswordStorage implements MustChangePasswordStorage {
  SecureMustChangePasswordStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _key = 'must_change_password';
  final FlutterSecureStorage _storage;

  @override
  Future<bool> read() async {
    final stored = await _storage.read(key: _key);
    return stored == 'true';
  }

  @override
  Future<void> write({required bool value}) {
    return value
        ? _storage.write(key: _key, value: 'true')
        : _storage.delete(key: _key);
  }
}

final mustChangePasswordStorageProvider = Provider<MustChangePasswordStorage>(
  (ref) => SecureMustChangePasswordStorage(),
);
