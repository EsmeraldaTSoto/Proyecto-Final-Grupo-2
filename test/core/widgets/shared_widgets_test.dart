import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('LoadingView muestra el indicador y el mensaje', (tester) async {
    await tester.pumpWidget(
      _wrap(const LoadingView(message: 'Cargando facturas')),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Cargando facturas'), findsOneWidget);
  });

  testWidgets('ErrorView con onRetry muestra el botón y lo llama', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      _wrap(ErrorView(message: 'Sin conexión', onRetry: () => retries++)),
    );

    expect(find.text('Sin conexión'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    expect(retries, 1);
  });

  testWidgets('ErrorView sin onRetry no muestra el botón', (tester) async {
    await tester.pumpWidget(_wrap(const ErrorView(message: 'Error')));

    expect(find.text('Reintentar'), findsNothing);
  });
}
