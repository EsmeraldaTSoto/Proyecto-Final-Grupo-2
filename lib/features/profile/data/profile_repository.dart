// Esmeralda Soto 2024-1861
import 'dart:io';

import 'package:billify/core/config/api_endpoints.dart';
import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/auth/data/api_guard.dart';
import 'package:dio/dio.dart';

/// Foto de perfil: `POST/DELETE /auth/me/foto` (auth: token).
class ProfileRepository {
  ProfileRepository(this._dio);

  static const int maxPhotoBytes = 6 * 1024 * 1024;

  final Dio _dio;

  /// Sube la imagen (JPG, PNG o WebP, máx. 6 MB) en el campo `foto`.
  /// Devuelve la `foto_url` pública.
  Future<String> uploadPhoto(String path) {
    return guardApi(() async {
      final file = File(path);
      if (await file.length() > maxPhotoBytes) {
        throw const ValidationException('La imagen supera los 6 MB.');
      }
      final name = path.split(RegExp(r'[\\/]')).last;
      final form = FormData.fromMap({
        'foto': await MultipartFile.fromFile(
          path,
          filename: name,
          contentType: DioMediaType.parse(_mimeFor(name)),
        ),
      });
      final res = await _dio.post<dynamic>(
        ApiEndpoints.profilePhoto,
        data: form,
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      final url = bodyAsMap(res)['foto_url'];
      if (url is! String || url.isEmpty) throw const UnknownApiException();
      return url;
    });
  }

  Future<void> deletePhoto() {
    return guardApi(() async {
      await _dio.delete<dynamic>(ApiEndpoints.profilePhoto);
    });
  }

  static String _mimeFor(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
