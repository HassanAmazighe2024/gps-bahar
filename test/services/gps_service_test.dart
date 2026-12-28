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
}
