import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/services/gps_service.dart';

void main() {
  group('GpsService.distanceBetween', () {
    test('returns zero for identical coordinates', () {
      const gpsService = GpsService();

      final distance = gpsService.distanceBetween(
        startLatitude: 23.7,
        startLongitude: -15.9,
        endLatitude: 23.7,
        endLongitude: -15.9,
      );

      expect(distance, 0);
    });
  });

  group('GpsService.bearingBetween', () {
    test('returns eastward bearing for a point due east', () {
      const gpsService = GpsService();

      final bearing = gpsService.bearingBetween(
        startLatitude: 0,
        startLongitude: 0,
        endLatitude: 0,
        endLongitude: 1,
      );

      expect(bearing, closeTo(90, 0.001));
    });
  });
}
