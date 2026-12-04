// Esmeralda Soto 2024-1861
import 'package:billify/features/auth/data/must_change_password_storage.dart';

/// [MustChangePasswordStorage] en memoria para pruebas. [value] queda expuesto
/// para comprobar qué se guardó o se borró.
class InMemoryMustChangePasswordStorage implements MustChangePasswordStorage {
  InMemoryMustChangePasswordStorage([this.value = false]);

  bool value;

  @override
  Future<bool> read() async => value;

  @override
  Future<void> write({required bool value}) async {
    this.value = value;
  }
}
