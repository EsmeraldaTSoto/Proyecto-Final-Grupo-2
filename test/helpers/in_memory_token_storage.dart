import 'package:billify/core/storage/token_storage.dart';

/// [TokenStorage] en memoria para pruebas. [token] queda expuesto para
/// comprobar qué se guardó o se borró.
class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async {
    token = value;
  }

  @override
  Future<void> delete() async {
    token = null;
  }
}
