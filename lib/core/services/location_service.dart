import 'package:geolocator/geolocator.dart';

/// A resolved location fix plus the accuracy/timestamp the emergency API expects.
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime timestamp;
}

/// Why a location could not be obtained — surfaced to the UI verbatim.
enum LocationFailure {
  servicesDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class LocationResult {
  const LocationResult.success(this.fix)
      : failure = null,
        message = null;
  const LocationResult.failure(this.failure, this.message) : fix = null;

  final LocationFix? fix;
  final LocationFailure? failure;
  final String? message;

  bool get hasFix => fix != null;
}

/// Thin wrappers over `geolocator`. Never returns a fake coordinate.
class LocationService {
  const LocationService();

  Future<LocationResult> getCurrentFix() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult.failure(
          LocationFailure.servicesDisabled,
          'Location services are turned off.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult.failure(
          LocationFailure.permissionDenied,
          'Location permission was denied.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult.failure(
          LocationFailure.permissionDeniedForever,
          'Location permission is permanently denied. Enable it in Settings.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      return LocationResult.success(
        LocationFix(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
          timestamp: position.timestamp,
        ),
      );
    } catch (e) {
      return LocationResult.failure(LocationFailure.unavailable, 'Could not get a location: $e');
    }
  }

  Future<LocationPermission> checkPermission() async {
    try {
      return await Geolocator.checkPermission();
    } catch (_) {
      return LocationPermission.denied;
    }
  }

  Future<LocationPermission> requestPermission() async {
    try {
      return await Geolocator.requestPermission();
    } catch (_) {
      return LocationPermission.denied;
    }
  }

  Stream<Position> positionStream() => Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
}
