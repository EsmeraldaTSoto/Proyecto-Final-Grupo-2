import 'package:billify/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Validators.email', () {
    test('acepta un correo válido, aun con espacios a los lados', () {
      expect(Validators.email('ana@correo.com'), isNull);
      expect(Validators.email('  ana@correo.com  '), isNull);
    });

    test('rechaza un correo mal escrito', () {
      expect(Validators.email('ana@correo'), 'Escribe un correo válido.');
      expect(Validators.email('ana correo.com'), 'Escribe un correo válido.');
    });

    test('vacío es obligatorio por defecto', () {
      expect(Validators.email(null), 'El correo es obligatorio.');
      expect(Validators.email('   '), 'El correo es obligatorio.');
    });

    test('vacío es válido si el campo es opcional', () {
      expect(Validators.email('', optional: true), isNull);
      expect(
        Validators.email('mal', optional: true),
        'Escribe un correo válido.',
      );
    });
  });

  group('Validators.notEmpty', () {
    test('usa el mensaje por defecto', () {
      expect(Validators.notEmpty(null), 'Este campo es obligatorio.');
      expect(Validators.notEmpty('  '), 'Este campo es obligatorio.');
    });

    test('usa el mensaje que se le pasa', () {
      expect(
        Validators.notEmpty('', 'La clave es obligatoria.'),
        'La clave es obligatoria.',
      );
    });

    test('acepta un valor con texto', () {
      expect(Validators.notEmpty('Ana'), isNull);
    });
  });
}
