import 'package:billify/features/clients/domain/client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee un cliente tal como lo devuelve el API', () {
    final client = Client.fromJson({
      'id': 'a1',
      'nombre': 'EMPRESA EJEMPLO SRL',
      'rnc': '131880681',
      'latitud': null,
      'longitud': '-69.9312',
    });

    expect(client.name, 'EMPRESA EJEMPLO SRL');
    expect(client.latitude, isNull);
    expect(client.longitude, -69.9312);
    expect(client.phone, isEmpty);
    expect(client.hasValidRnc, isTrue);
  });

  test('valida RNC de 9 dígitos y cédula de 11', () {
    expect(Client.isValidRnc('131880681'), isTrue);
    expect(Client.isValidRnc('001-1234567-8'), isTrue);
    expect(Client.isValidRnc('1234'), isFalse);
    expect(Client.isValidRnc('13188068A'), isFalse);
  });

  test('no envía los campos en null y limpia el RNC', () {
    const input = ClientInput(name: '  Ana  ', rnc: '1-31-88068-1');

    expect(input.toJson(), {'nombre': 'Ana', 'rnc': '131880681'});
  });
}
