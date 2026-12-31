import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/track.dart';
import 'package:gps_bahar/utils/track_polyline_cache.dart';

void main() {
  const colorValue = 0xFFFF0000;
  final start = DateTime.utc(2026, 12, 31, 8);

  TrackPoint point(int index, {Duration? offset}) => TrackPoint(
        latitude: 23.7 + index * 0.001,
        longitude: -15.9,
        recordedAt: start + (offset ?? Duration(seconds: index * 10)),
      );

  Track track(
    List<TrackPoint> points, {
    String id = 'active',
    int color = colorValue,
  }) =>
      Track(
        id: id,
        name: '',
        startedAt: start,
        endedAt: null,
        colorValue: color,
        points: UnmodifiableListView<TrackPoint>(points),
      );

  test('updates only the current chunk as active points are appended', () {
    final points = <TrackPoint>[point(0), point(1), point(2)];
    final cache = TrackPolylineCache(maxPointsPerPolyline: 3);

    final first = cache.update(track(points));
    expect(first, hasLength(1));
    expect(first.single.points, hasLength(3));

    points.add(point(3));
    final second = cache.update(track(points));

    expect(second, hasLength(2));
    expect(identical(second.first, first.first), isTrue);
    expect(second.last.points, hasLength(2));
    expect(second.last.points.first.latitude, points[2].latitude);
    expect(second.last.points.last.latitude, points[3].latitude);
  });

  test('keeps time-gap segmentation without drawing across the gap', () {
    final points = <TrackPoint>[
      point(0),
      point(1),
      point(2, offset: const Duration(minutes: 3)),
      point(3, offset: const Duration(minutes: 3, seconds: 10)),
    ];
    final cache = TrackPolylineCache();

    final lines = cache.update(track(points));

    expect(lines, hasLength(2));
    expect(lines[0].points, hasLength(2));
    expect(lines[1].points, hasLength(2));
    expect(lines[0].points.last.latitude, points[1].latitude);
    expect(lines[1].points.first.latitude, points[2].latitude);
  });

  test('rebuilds when track identity or color changes', () {
    final points = <TrackPoint>[point(0), point(1)];
    final cache = TrackPolylineCache();
    final first = cache.update(track(points));
    final changedColor = cache.update(track(
      points,
      color: 0xFF00FF00,
    ));

    expect(changedColor.single.color, isNot(first.single.color));
    final newTrack = cache.update(track(points, id: 'another'));
    expect(newTrack, hasLength(1));
  });

  test('clears cached geometry when no active track remains', () {
    final cache = TrackPolylineCache();
    final lines = cache.update(track(<TrackPoint>[point(0), point(1)]));
    expect(lines, hasLength(1));

    expect(cache.update(null), isEmpty);
  });
}
