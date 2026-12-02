class AppConfig {
  const AppConfig._();

  /// URL base del API del curso.
  static const String baseUrl = 'https://factura.ia3x.com/apix';

  /// Matricula del capitán.
  static const String studentId = '20242153';

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration sendTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
}
