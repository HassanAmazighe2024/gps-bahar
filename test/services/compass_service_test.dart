import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/services/compass_service.dart';

void main() {
  group('CompassService.magneticDeclination', () {
    test('returns a finite WMM2025 declination for Dakhla', () {
      final compassService = CompassService();

      final declination = compassService.magneticDeclination(
        latitude: 23.7,
        longitude: -15.9,
        date: DateTime.utc(2026, 12, 29),
      );

      expect(declination.isFinite, isTrue);
      expect(declination, inInclusiveRange(-180, 180));
    });

    test('rejects dates outside the WMM2025 validity period', () {
      final compassService = CompassService();

      expect(
        () => compassService.magneticDeclination(
          latitude: 23.7,
          longitude: -15.9,
          date: DateTime.utc(2030, 1, 1),
        ),
        throwsStateError,
      );
    });
  });
}
