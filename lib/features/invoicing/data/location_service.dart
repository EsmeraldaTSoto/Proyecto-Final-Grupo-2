import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

class GeoCoordinates {
  const GeoCoordinates({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

class LocationService {
  const LocationService();

  static const Duration maxLastKnownAge = Duration(minutes: 5);
  static const Duration maxApproximateAge = Duration(minutes: 30);

  // Obtiene las coordenadas actuales si hay permiso y ubicación activa.
  // Usa precisión media (Wi-Fi + GPS) para fijar rápido en interiores y
  // recurre a la última ubicación conocida solo si tiene menos de 5 minutos.
  Future<GeoCoordinates?> getCurrentCoordinates() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      // Con "ubicación aproximada" Android solo entrega ubicaciones de baja
      // precisión y con poca frecuencia: se pide precisión baja, se espera más
      // y se acepta una última ubicación más vieja (igual es de ~2 km).
      final reduced =
          await Geolocator.getLocationAccuracy() ==
          LocationAccuracyStatus.reduced;
      final maxAge = reduced ? maxApproximateAge : maxLastKnownAge;

      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: reduced ? LocationAccuracy.low : LocationAccuracy.medium,
            timeLimit: Duration(seconds: reduced ? 20 : 12),
          ),
        );

        return GeoCoordinates(
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } catch (_) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null &&
            DateTime.now().difference(lastKnown.timestamp) < maxAge) {
          return GeoCoordinates(
            latitude: lastKnown.latitude,
            longitude: lastKnown.longitude,
          );
        }
        return null;
      }
    } catch (_) {
      return null;
    }
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => const LocationService(),
);
