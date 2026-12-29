import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/utils/distance_formatter.dart';

void main() {
  group('formatDistance', () {
    test('formats kilometres from the internal metre value', () {
      expect(
        formatDistance(1852, unit: DistanceUnit.kilometres),
        '1.85 km',
      );
    });

    test('formats sub-nautical distances in cables', () {
      expect(
        formatDistance(185.2, unit: DistanceUnit.nautical),
        '1 Cable',
      );
      expect(
        formatDistance(926, unit: DistanceUnit.nautical),
        '5 Cable',
      );
    });

    test('formats nautical miles with remaining cables', () {
      expect(
        formatDistance(1852, unit: DistanceUnit.nautical),
        '1 NM',
      );
      expect(
        formatDistance(2222.4, unit: DistanceUnit.nautical),
        '1 NM 2 Cable',
      );
      expect(
        formatDistance(3704, unit: DistanceUnit.nautical),
        '2 NM',
      );
    });

    test('rounds a near-ten-cable value to a nautical mile', () {
      expect(
        formatDistance(1845.5, unit: DistanceUnit.nautical),
        '1 NM',
      );
    });

    test('does not display invalid or negative distances', () {
      expect(formatDistance(double.nan, unit: DistanceUnit.nautical), '—');
      expect(formatDistance(double.infinity, unit: DistanceUnit.kilometres), '—');
      expect(formatDistance(-1, unit: DistanceUnit.kilometres), '—');
    });
  });
}
