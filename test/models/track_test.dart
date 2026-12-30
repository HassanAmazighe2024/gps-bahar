import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/track.dart';

void main() {
  group('Track JSON', () {
    final start = DateTime.utc(2026, 12, 30, 8);
    final end = DateTime.utc(2026, 12, 30, 9);

    test('round-trips a saved track and its GPS points', () {
      final track = Track(
        id: 'track-1',
        name: 'رحلة الصيد',
        startedAt: start,
        endedAt: end,
        colorValue: 0xFF197BBF,
        points: [
          TrackPoint(
            latitude: 23.7,
            longitude: -15.9,
            recordedAt: start,
          ),
          TrackPoint(
            latitude: 23.71,
            longitude: -15.91,
            recordedAt: end,
          ),
        ],
      );

      final restored = Track.fromJson(track.toJson());

      expect(restored.id, track.id);
      expect(restored.name, track.name);
      expect(restored.startedAt, start);
      expect(restored.endedAt, end);
      expect(restored.colorValue, track.colorValue);
      expect(restored.points, hasLength(2));
      expect(restored.points.last.latitude, 23.71);
      expect(restored.isRecording, isFalse);
    });

    test('keeps an unfinished recording unfinished after serialization', () {
      final track = Track(
        id: 'active-1',
        name: '',
        startedAt: start,
        endedAt: null,
        colorValue: 0xFFFF0000,
        points: [
          TrackPoint(
            latitude: 23.7,
            longitude: -15.9,
            recordedAt: start,
          ),
        ],
      );

      final restored = Track.fromJson(track.toJson());

      expect(restored.isRecording, isTrue);
      expect(restored.endedAt, isNull);
      expect(restored.points, hasLength(1));
    });

    test('rejects invalid coordinates', () {
      expect(
        () => TrackPoint.fromJson({
          'latitude': 91,
          'longitude': -15.9,
          'recordedAt': start.toIso8601String(),
        }),
        throwsFormatException,
      );
    });
  });
}
