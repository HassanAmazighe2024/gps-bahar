import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Encapsulates the Geolocator platform API used by GPS Bahar.
///
/// This service does not own the active stream subscription or app lifecycle.
/// HomePage retains that ownership so the current GPS lifecycle behaviour stays
/// explicit and shared across the Compass and Map screens.
class GpsService {
  const GpsService();
  Future<LocationPermission> checkPermission() {
    return Geolocator.checkPermission();
  }

  Future<LocationPermission> requestPermission() {
    return Geolocator.requestPermission();
  }

  Future<bool> isLocationServiceEnabled() {
    return Geolocator.isLocationServiceEnabled();
  }

  Stream<Position> getPositionStream() {
    final LocationSettings settings = switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 1),
          forceLocationManager: false,
        ),
      TargetPlatform.iOS => AppleSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 0,
          activityType: ActivityType.fitness,
          pauseLocationUpdatesAutomatically: false,
        ),
      _ => const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 0,
        ),
    };
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  Future<bool> openAppSettings() {
    return Geolocator.openAppSettings();
  }

  Future<bool> openLocationSettings() {
    return Geolocator.openLocationSettings();
  }

  double distanceBetween({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    return Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
  }

  double bearingBetween({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    return Geolocator.bearingBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
  }
}
