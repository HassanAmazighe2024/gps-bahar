import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/waypoint.dart';

void main() {
  group('Waypoint JSON', () {
    test('round-trips a named coordinate with its note and creation time', () {
      final waypoint = Waypoint(
        id: 'spot-1',
        name: 'مكان الصيد',
        latitude: 23.7136,
        longitude: -15.9355,
        note: 'قاع رملي قرب العلامة',
        createdAt: DateTime(2026, 12, 28, 14, 30, 25),
      );

      final restored = Waypoint.fromJson(waypoint.toJson());

      expect(restored.id, waypoint.id);
      expect(restored.name, waypoint.name);
      expect(restored.latitude, waypoint.latitude);
      expect(restored.longitude, waypoint.longitude);
      expect(restored.note, waypoint.note);
      expect(restored.createdAt, waypoint.createdAt);
    });

    test('reads older saved data without note or creation date', () {
      final restored = Waypoint.fromJson({
        'id': 'old-spot',
        'name': 'موقع قديم',
        'latitude': 23.7,
        'longitude': -15.9,
      });

      expect(restored.note, '');
      expect(restored.createdAt, isNull);
    });

    test('rejects coordinates outside valid latitude and longitude ranges',
        () {
      expect(
        () => Waypoint.fromJson({
          'id': 'bad-latitude',
          'name': 'Bad',
          'latitude': 91,
          'longitude': 0,
        }),
        throwsFormatException,
      );
      expect(
        () => Waypoint.fromJson({
          'id': 'bad-longitude',
          'name': 'Bad',
          'latitude': 0,
          'longitude': 181,
        }),
        throwsFormatException,
      );
    });

    test('rejects an empty name', () {
      expect(
        () => Waypoint.fromJson({
          'id': 'empty-name',
          'name': '  ',
          'latitude': 0,
          'longitude': 0,
        }),
        throwsFormatException,
      );
    });
  });
}
