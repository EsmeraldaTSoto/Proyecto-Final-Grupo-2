/// Rutas del API (https://factura.ia3x.com/apix/docs, versión 1.5.0), relativas
/// a `AppConfig.baseUrl`. Los ids se agregan al usarlas: `'${clients}/$id'`.
/// Cada rol agrega aquí las rutas nuevas que necesite su módulo.
class ApiEndpoints {
  const ApiEndpoints._();

  // Cuenta y sesión (rol 2 - Esmeralda Soto 2024-1861)
  static const String register = '/usuarios';
  static const String login = '/auth/login';
  static const String recoverPassword = '/auth/reset';
  static const String changePassword = '/auth/cambiar-clave';
  static const String logout = '/auth/logout';
  static const String me = '/auth/me';
  static const String profilePhoto = '/auth/me/foto';
  static const String company = '/empresa';
  static const String companyLogo = '/empresa/logo';

  // Clientes y productos (rol 3)
  static const String clients = '/clientes';
  static const String products = '/productos';
  static const String rncLookup = '/rnc';
  static const String catalogs = '/catalogos';
  static const String news = '/noticias';

  // Emisión y facturas (roles 4, 5 y 6)
  static const String emitInvoice = '/facturas';
  static const String invoices = '/facturas';
  static const String calculateInvoice = '/facturas/calcular';
  static const String verifyInvoice = '/facturas/verificar';
  static const String drafts = '/borradores';

  // Utilidades
  static const String exchangeRates = '/tasas';

  // Dashboard y estadísticas (rol 5)
  static const String statistics = '/estadisticas';

  // Comunidad (rol 7)
  static const String videos = '/videos';
  static const String forumPosts = '/foro/preguntas';
}
