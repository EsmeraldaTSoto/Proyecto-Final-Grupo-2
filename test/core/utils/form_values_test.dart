import 'package:billify/core/utils/form_values.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('omite un campo vacío que no tenía valor', () {
    expect(optionalText('  '), isNull);
    expect(optionalText('', ''), isNull);
  });

  test('envía vacío para borrar un valor que ya existía', () {
    expect(optionalText('', '809-555-1234'), '');
    expect(optionalText(' nuevo ', 'viejo'), 'nuevo');
  });
}
