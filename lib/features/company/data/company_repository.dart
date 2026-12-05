// Esmeralda Soto 2024-1861
import 'dart:io';

import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/auth/data/api_guard.dart';
import 'package:billify/features/company/domain/company.dart';
import 'package:dio/dio.dart';

/// Mi empresa: datos y logo que se imprimen en los PDF.
///
/// - `GET /empresa`, `PUT /empresa` y `DELETE /empresa` (auth: token).
/// - `POST /empresa/logo` y `DELETE /empresa/logo` (auth: token).
class CompanyRepository {
  CompanyRepository(this._dio);

  /// Límite que acepta el API para el logo.
  static const int maxLogoBytes = 6 * 1024 * 1024;

  final Dio _dio;

  /// Datos efectivos de la empresa. Si no está configurada, el API devuelve
  /// el nombre y el correo del usuario.
  Future<Company> fetch() {
    return guardApi(() async {
      final res = await _dio.get<dynamic>(ApiEndpoints.company);
      return _parse(res);
    });
  }

  /// Guarda los datos. El API trata el `PUT` como parcial y un campo vacío
  /// (`""`) lo borra, por eso se mandan todos los campos del formulario.
  Future<Company> save({
    required String name,
    String tradeName = '',
    String address = '',
    String phone = '',
    String email = '',
    String website = '',
  }) {
    return guardApi(() async {
      final res = await _dio.put<dynamic>(
        ApiEndpoints.company,
        data: {
          'nombre': name,
          'nombre_comercial': tradeName,
          'direccion': address,
          'telefono': phone,
          'correo': email,
          'sitio_web': website,
        },
      );
      return _parse(res);
    });
  }

  /// Borra los datos de la empresa (el logo se conserva) y devuelve lo que
  /// quedó: el nombre y el correo del usuario.
  Future<Company> reset() {
    return guardApi(() async {
      await _dio.delete<dynamic>(ApiEndpoints.company);
      final res = await _dio.get<dynamic>(ApiEndpoints.company);
      return _parse(res);
    });
  }

  /// Sube el logo (JPG, PNG o WebP, máx. 6 MB) en el campo `logo`.
  /// Devuelve la `logo_url` pública. El API lo reduce a 400 px.
  Future<String> uploadLogo(String path) {
    return guardApi(() async {
      final file = File(path);
      if (await file.length() > maxLogoBytes) {
        throw const ValidationException('La imagen supera los 6 MB.');
      }
      final name = path.split(RegExp(r'[\\/]')).last;
      final form = FormData.fromMap({
        'logo': await MultipartFile.fromFile(
          path,
          filename: name,
          contentType: DioMediaType.parse(_mimeFor(name)),
        ),
      });
      final res = await _dio.post<dynamic>(
        ApiEndpoints.companyLogo,
        data: form,
      );
      final url = bodyAsMap(res)['logo_url'];
      if (url is! String || url.isEmpty) throw const UnknownApiException();
      return url;
    });
  }

  /// Quita el logo propio; el API vuelve a usar el logo por defecto.
  Future<void> deleteLogo() {
    return guardApi(() async {
      await _dio.delete<dynamic>(ApiEndpoints.companyLogo);
    });
  }

  /// Lee el objeto `empresa` del cuerpo de la respuesta.
  Company _parse(Response<dynamic> res) {
    final data = bodyAsMap(res)['empresa'];
    if (data is! Map<String, dynamic>) throw const UnknownApiException();
    return Company.fromJson(data);
  }

  static String _mimeFor(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
