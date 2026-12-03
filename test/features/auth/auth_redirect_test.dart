// Esmeralda Soto 2024-1861
import 'package:billify/core/session/session_notifier.dart';
import 'package:billify/features/auth/auth_routes.dart';
import 'package:flutter_test/flutter_test.dart';

String? _redirect(
    SessionStatus session,
    String location, {
      bool mustChange = false,
    }) => authRedirect(
  session: session,
  mustChangePassword: mustChange,
  location: location,
);

void main() {
  test('sesión desconocida no redirige', () {
    expect(_redirect(SessionStatus.unknown, '/facturas'), isNull);
  });

  test('sin sesión, una ruta privada lleva al login', () {
    expect(
      _redirect(SessionStatus.unauthenticated, '/facturas'),
      AuthRoutes.login,
    );
  });

  test('sin sesión, login, registro y recuperar quedan accesibles', () {
    for (final route in AuthRoutes.publicRoutes) {
      expect(_redirect(SessionStatus.unauthenticated, route), isNull);
    }
  });

  test('con sesión, login y registro llevan al inicio', () {
    expect(
      _redirect(SessionStatus.authenticated, AuthRoutes.login),
      AuthRoutes.afterAuth,
    );
    expect(
      _redirect(SessionStatus.authenticated, AuthRoutes.register),
      AuthRoutes.afterAuth,
    );
  });

  test('con sesión, el perfil y las demás rutas no se tocan', () {
    expect(_redirect(SessionStatus.authenticated, AuthRoutes.profile), isNull);
  });

  test('con clave temporal pendiente, todo lleva a cambiar clave', () {
    expect(
      _redirect(SessionStatus.authenticated, '/facturas', mustChange: true),
      AuthRoutes.changePassword,
    );
    expect(
      _redirect(
        SessionStatus.authenticated,
        AuthRoutes.changePassword,
        mustChange: true,
      ),
      isNull,
    );
  });
}
