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

  group('parseCoordinate', () {
    test('parses decimal degrees and hemisphere letters', () {
      expect(
        parseCoordinate('23.70525° N', latitude: true),
        closeTo(23.70525, 0.00000001),
      );
      expect(
        parseCoordinate('015.90000° W', latitude: false),
        closeTo(-15.9, 0.00000001),
      );
    });

    test('parses degrees and decimal minutes', () {
      expect(
        parseCoordinate("23° 42.315′ N", latitude: true),
        closeTo(23.70525, 0.00000001),
      );
      expect(
        parseCoordinate("015° 54.000′ W", latitude: false),
        closeTo(-15.9, 0.00000001),
      );
    });

    test('parses degrees, minutes, and seconds', () {
      expect(
        parseCoordinate('23° 42′ 18.9″ N', latitude: true),
        closeTo(23.70525, 0.00000001),
      );
      expect(
        parseCoordinate('015° 54′ 00.0″ W', latitude: false),
        closeTo(-15.9, 0.00000001),
      );
    });

    test('keeps accepting signed decimal input and decimal commas', () {
      expect(
        parseCoordinate('-15,90000', latitude: false),
        closeTo(-15.9, 0.00000001),
      );
      expect(parseCoordinate('23.5', latitude: true), 23.5);
    });

    test('rejects invalid formats, axes, minutes, and coordinate ranges', () {
      expect(parseCoordinate('not a coordinate', latitude: true), isNull);
      expect(parseCoordinate('23° 60.000′ N', latitude: true), isNull);
      expect(parseCoordinate('23° 10′ 60.0″ N', latitude: true), isNull);
      expect(parseCoordinate('23.5° W', latitude: true), isNull);
      expect(parseCoordinate('181.0° E', latitude: false), isNull);
      expect(parseCoordinate('90° 00.1′ N', latitude: true), isNull);
    });
  });

}
