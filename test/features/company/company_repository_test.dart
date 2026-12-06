// Esmeralda Soto 2024-1861
import 'dart:io';

import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/company/data/company_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

/// Objeto `empresa` como lo devuelve el API.
Map<String, dynamic> _companyJson({
  bool configured = true,
  String? logoUrl = 'https://example.test/logo.png',
}) => {
  'configurada': configured,
  'nombre': 'Repuestos Gómez SRL',
  'nombre_comercial': 'Repuestos Gómez',
  'direccion': 'Calle Duarte 12, Santiago',
  'telefono': '809-555-4321',
  'correo': 'ventas@repuestosgomez.do',
  'sitio_web': 'https://repuestosgomez.do',
  'rnc_impreso': '130000000',
  'logo_url': logoUrl,
  'usa_logo_por_defecto': logoUrl == null,
  'logo_por_defecto_url': 'https://example.test/default.png',
};

CompanyRepository _repository(FakeAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
    ..httpClientAdapter = adapter;
  return CompanyRepository(dio);
}

/// Crea una carpeta temporal y la borra al terminar el test.
/// En Windows el archivo puede seguir abierto un momento; como está en la
/// carpeta temporal del sistema, si no se puede borrar se ignora.
Directory _tempDir() {
  final dir = Directory.systemTemp.createTempSync('logo_test');
  addTearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Se queda en la carpeta temporal; el sistema la limpia después.
    }
  });
  return dir;
}

void main() {
  test('fetch lee los datos de la empresa', () async {
    final adapter = FakeAdapter(
      (_) => jsonResponse({'ok': true, 'empresa': _companyJson()}, 200),
    );

    final company = await _repository(adapter).fetch();

    expect(company.configured, isTrue);
    expect(company.name, 'Repuestos Gómez SRL');
    expect(company.tradeName, 'Repuestos Gómez');
    expect(company.printedRnc, '130000000');
    expect(company.hasOwnLogo, isTrue);
    expect(adapter.lastRequest?.method, 'GET');
    expect(adapter.lastRequest?.path, ApiEndpoints.company);
  });

  test('fetch sin configurar ni logo propio usa el logo por defecto', () async {
    final adapter = FakeAdapter(
      (_) => jsonResponse({
        'ok': true,
        'empresa': {
          'configurada': false,
          'nombre': 'Juan Pérez',
          'correo': 'juan@correo.com',
          'logo_url': null,
          'usa_logo_por_defecto': true,
          'logo_por_defecto_url': 'https://example.test/default.png',
        },
      }, 200),
    );

    final company = await _repository(adapter).fetch();

    expect(company.configured, isFalse);
    expect(company.hasOwnLogo, isFalse);
    expect(company.usesDefaultLogo, isTrue);
    expect(company.tradeName, isEmpty);
  });

  test('save manda los campos con PUT y devuelve la empresa', () async {
    final adapter = FakeAdapter(
      (_) => jsonResponse({
        'ok': true,
        'mensaje': 'Guardada',
        'empresa': _companyJson(),
      }, 200),
    );

    final company = await _repository(adapter).save(
      name: 'Repuestos Gómez SRL',
      tradeName: 'Repuestos Gómez',
      phone: '809-555-4321',
    );

    final request = adapter.lastRequest!;
    expect(request.method, 'PUT');
    expect(request.path, ApiEndpoints.company);
    final body = request.data as Map<String, dynamic>;
    expect(body['nombre'], 'Repuestos Gómez SRL');
    expect(body['nombre_comercial'], 'Repuestos Gómez');
    // Los campos vacíos se mandan como "" para que el API los borre.
    expect(body['direccion'], '');
    expect(company.name, 'Repuestos Gómez SRL');
  });

  test('uploadLogo sube el archivo en el campo logo', () async {
    final dir = _tempDir();
    final file = File('${dir.path}/logo.png')..writeAsBytesSync([1, 2, 3]);
    final adapter = FakeAdapter(
      (_) => jsonResponse({
        'ok': true,
        'logo_url': 'https://example.test/nuevo.png',
      }, 201),
    );

    final url = await _repository(adapter).uploadLogo(file.path);

    expect(url, 'https://example.test/nuevo.png');
    final request = adapter.lastRequest!;
    expect(request.method, 'POST');
    expect(request.path, ApiEndpoints.companyLogo);
    final form = request.data as FormData;
    expect(form.files.single.key, 'logo');
  });

  test('uploadLogo rechaza imágenes de más de 6 MB', () async {
    final dir = _tempDir();
    final file = File('${dir.path}/grande.png')
      ..writeAsBytesSync(List.filled(CompanyRepository.maxLogoBytes + 1, 0));
    final adapter = FakeAdapter((_) => jsonResponse({'ok': true}, 201));

    await expectLater(
      () => _repository(adapter).uploadLogo(file.path),
      throwsA(isA<ValidationException>()),
    );
    // No se llegó a llamar al API.
    expect(adapter.lastRequest, isNull);
  });

  test(
    'fetch tolera un valor que no es booleano en usa_logo_por_defecto',
    () async {
      final adapter = FakeAdapter(
        (_) => jsonResponse({
          'ok': true,
          'empresa': {
            'configurada': true,
            'nombre': 'Repuestos Gómez SRL',
            'logo_url': null,
            'usa_logo_por_defecto': 1,
          },
        }, 200),
      );

      final company = await _repository(adapter).fetch();

      // No lanza, y se deduce de que no hay logo propio.
      expect(company.usesDefaultLogo, isTrue);
      expect(company.hasOwnLogo, isFalse);
    },
  );
}
