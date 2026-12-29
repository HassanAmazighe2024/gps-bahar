import 'package:flutter_test/flutter_test.dart';
import 'package:true_compass/true_compass.dart';

void main() {
  group('WMM2025 magnetic declination', () {
    test('returns a finite in-range declination for Dakhla', () {
      final field = MagneticDeclination.field(
        latitude: 23.7,
        longitude: -15.9,
        date: DateTime.utc(2026, 12, 29),
      );

      expect(field.isWithinValidity, isTrue);
      expect(field.declination.isFinite, isTrue);
      expect(field.declination, inInclusiveRange(-180, 180));
    });

    test('marks dates beyond 2030.0 as outside model validity', () {
      final field = MagneticDeclination.field(
        latitude: 23.7,
        longitude: -15.9,
        date: DateTime.utc(2030, 1, 2),
      );

      expect(field.isWithinValidity, isFalse);
    });
  });
}
