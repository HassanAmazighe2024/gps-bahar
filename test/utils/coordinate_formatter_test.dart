import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/utils/coordinate_formatter.dart';

void main() {
  group('formatCoordinate', () {
    test('uses degrees and decimal minutes by default', () {
      expect(
        formatCoordinate(23.70525, latitude: true),
        "23° 42.315′ N",
      );
      expect(
        formatCoordinate(-15.9, latitude: false),
        "015° 54.000′ W",
      );
    });

    test('supports decimal degrees with Western digits', () {
      expect(
        formatCoordinate(
          23.70525,
          latitude: true,
          format: CoordinateFormat.decimalDegrees,
        ),
        '23.70525° N',
      );
    });

    test('supports degrees, minutes, and seconds', () {
      expect(
        formatCoordinate(
          23.70525,
          latitude: true,
          format: CoordinateFormat.degreesMinutesSeconds,
        ),
        '23° 42′ 18.9″ N',
      );
    });

    test('carries rounded minutes into the degree', () {
      expect(
        formatCoordinate(12.9999999, latitude: true),
        "13° 00.000′ N",
      );
    });

    test('rejects invalid coordinates', () {
      expect(formatCoordinate(double.nan, latitude: true), '—');
      expect(formatCoordinate(91, latitude: true), '—');
      expect(formatCoordinate(181, latitude: false), '—');
    });
  });
}
