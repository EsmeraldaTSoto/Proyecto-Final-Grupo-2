import 'package:billify/core/theme/theme_mode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sin tema guardado usa el del sistema', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(themeModeProvider.notifier).ready;

    expect(container.read(themeModeProvider), ThemeMode.system);
  });

  test('el tema elegido se recuerda al reabrir la app', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final first = ProviderContainer();
    await first.read(themeModeProvider.notifier).ready;
    await first.read(themeModeProvider.notifier).setMode(ThemeMode.dark);
    expect(first.read(themeModeProvider), ThemeMode.dark);
    first.dispose();

    final reopened = ProviderContainer();
    addTearDown(reopened.dispose);
    await reopened.read(themeModeProvider.notifier).ready;

    expect(reopened.read(themeModeProvider), ThemeMode.dark);
  });
}
