import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/utils/distance_formatter.dart';

void main() {
  group('formatDistance', () {
    test('formats distances below 1 km in metres for every unit', () {
      expect(formatDistance(45, unit: DistanceUnit.kilometres), '45 m');
      expect(formatDistance(185.2, unit: DistanceUnit.nautical), '185 m');
      expect(formatDistance(926, unit: DistanceUnit.internationalMiles), '926 m');
    });

    test('formats kilometres from the internal metre value', () {
      expect(
        formatDistance(1852, unit: DistanceUnit.kilometres),
        '1.85 km',
      );
    });

    test('formats nautical miles without cables', () {
      expect(
        formatDistance(1852, unit: DistanceUnit.nautical),
        '1.00 NM',
      );
      expect(
        formatDistance(2222.4, unit: DistanceUnit.nautical),
        '1.20 NM',
      );
      expect(
        formatDistance(3704, unit: DistanceUnit.nautical),
        '2.00 NM',
      );
    });

    test('formats international miles', () {
      expect(
        formatDistance(1609.344, unit: DistanceUnit.internationalMiles),
        '1.00 mi',
      );
    });

    test('uses metres only below the 1 km threshold', () {
      expect(formatDistance(999, unit: DistanceUnit.kilometres), '999 m');
      expect(
        formatDistance(1000, unit: DistanceUnit.kilometres),
        '1.00 km',
      );
    });

    test('does not display invalid or negative distances', () {
      expect(formatDistance(double.nan, unit: DistanceUnit.nautical), '—');
      expect(formatDistance(double.infinity, unit: DistanceUnit.kilometres), '—');
      expect(formatDistance(-1, unit: DistanceUnit.kilometres), '—');
    });
  });
}
