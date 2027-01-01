import 'package:material_ui/material_ui.dart' show Color;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/track.dart';

/// Incrementally prepares the active track's map geometry.
///
/// A fixed-size chunk is rebuilt as new points arrive. Completed chunks stay
/// unchanged, avoiding a full-history LatLng conversion on every GPS sample.
class TrackPolylineCache {
  TrackPolylineCache({this.maxPointsPerPolyline = 128}) {
    if (maxPointsPerPolyline < 2) {
      throw ArgumentError.value(
        maxPointsPerPolyline,
        'maxPointsPerPolyline',
        'Must be at least 2',
      );
    }
  }

  final int maxPointsPerPolyline;
  final List<Polyline> _polylines = [];
  final List<LatLng> _segmentPoints = [];

  String? _trackId;
  List<TrackPoint>? _pointsView;
  int? _colorValue;
  int _processedPointCount = 0;
  DateTime? _previousTime;
  int? _activePolylineIndex;

  List<Polyline> update(Track? track) {
    if (track == null) {
      clear();
      return const [];
    }

    final points = track.points;
    final mustRebuild = track.id != _trackId ||
        !identical(points, _pointsView) ||
        track.colorValue != _colorValue ||
        points.length < _processedPointCount;

    if (mustRebuild) {
      _resetFor(track);
    }

    for (var index = _processedPointCount;
        index < points.length;
        index++) {
      _appendPoint(points[index], track.colorValue);
    }
    _processedPointCount = points.length;

    // Only the small list of chunk references is copied; historical point
    // coordinates are not converted or copied again.
    return List<Polyline>.unmodifiable(_polylines);
  }

  void _resetFor(Track track) {
    _polylines.clear();
    _segmentPoints.clear();
    _trackId = track.id;
    _pointsView = track.points;
    _colorValue = track.colorValue;
    _processedPointCount = 0;
    _previousTime = null;
    _activePolylineIndex = null;
  }

  void _appendPoint(TrackPoint point, int colorValue) {
    final previousTime = _previousTime;
    if (previousTime != null &&
        point.recordedAt.difference(previousTime).inMinutes >= 2) {
      _segmentPoints.clear();
      _activePolylineIndex = null;
    }

    if (_segmentPoints.length >= maxPointsPerPolyline) {
      final lastPoint = _segmentPoints.last;
      _segmentPoints
        ..clear()
        ..add(lastPoint);
      _activePolylineIndex = null;
    }

    _segmentPoints.add(LatLng(point.latitude, point.longitude));
    if (_segmentPoints.length >= 2) {
      final polyline = Polyline(
        points: List<LatLng>.unmodifiable(_segmentPoints),
        color: Color(colorValue),
        strokeWidth: 4,
      );
      final activeIndex = _activePolylineIndex;
      if (activeIndex == null) {
        _polylines.add(polyline);
        _activePolylineIndex = _polylines.length - 1;
      } else {
        _polylines[activeIndex] = polyline;
      }
    }

    _previousTime = point.recordedAt;
  }

  void clear() {
    _polylines.clear();
    _segmentPoints.clear();
    _trackId = null;
    _pointsView = null;
    _colorValue = null;
    _processedPointCount = 0;
    _previousTime = null;
    _activePolylineIndex = null;
  }
}
