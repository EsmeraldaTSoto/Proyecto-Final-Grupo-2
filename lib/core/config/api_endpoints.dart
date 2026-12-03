/// IMPORTANTE: los valores `TODO_...` son marcadores. Reemplacenlos con las
/// rutas exactas de https://factura.ia3x.com/apix antes de integrar.
/// Agreguen, renombren o eliminen constantes según lo que documente el API.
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

  // Clientes y productos (rol 3)
  static const String clients = '/TODO_clients';
  static const String products = '/TODO_products';
  static const String rncLookup = '/TODO_rnc_lookup';
  static const String news = '/TODO_news';

  // Emisión y facturas (roles 4, 5 y 6)
  static const String emitInvoice = '/TODO_emit_invoice';
  static const String invoices = '/TODO_invoices';

  // Comunidad (rol 7)
  static const String videos = '/TODO_videos';
  static const String forumPosts = '/TODO_forum_posts';
}
