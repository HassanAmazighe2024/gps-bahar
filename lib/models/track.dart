class TrackPoint {
  const TrackPoint({
    required this.latitude,
    required this.longitude,
    required this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final DateTime recordedAt;

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'recordedAt': recordedAt.toIso8601String(),
      };

  factory TrackPoint.fromJson(Map<String, dynamic> json) {
    final latitudeValue = json['latitude'];
    final longitudeValue = json['longitude'];
    final recordedAtValue = json['recordedAt'];

    if (latitudeValue is! num || longitudeValue is! num) {
      throw const FormatException('Invalid track point coordinates');
    }
    if (recordedAtValue is! String) {
      throw const FormatException('Invalid track point timestamp');
    }

    final latitude = latitudeValue.toDouble();
    final longitude = longitudeValue.toDouble();
    final recordedAt = DateTime.tryParse(recordedAtValue);
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180 ||
        recordedAt == null) {
      throw const FormatException('Invalid track point data');
    }

    return TrackPoint(
      latitude: latitude,
      longitude: longitude,
      recordedAt: recordedAt,
    );
  }
}

class Track {
  const Track({
    required this.id,
    required this.name,
    required this.startedAt,
    required this.endedAt,
    required this.colorValue,
    required this.points,
  });

  final String id;
  final String name;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int colorValue;
  final List<TrackPoint> points;

  bool get isRecording => endedAt == null;

  Track copyWith({
    String? name,
    DateTime? endedAt,
    int? colorValue,
    List<TrackPoint>? points,
  }) {
    return Track(
      id: id,
      name: name ?? this.name,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      colorValue: colorValue ?? this.colorValue,
      points: points ?? this.points,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt?.toIso8601String(),
        'colorValue': colorValue,
        'points': points.map((point) => point.toJson()).toList(),
      };

  factory Track.fromJson(Map<String, dynamic> json) {
    final idValue = json['id'];
    final nameValue = json['name'];
    final startedAtValue = json['startedAt'];
    final endedAtValue = json['endedAt'];
    final colorValue = json['colorValue'];
    final pointsValue = json['points'];

    if (idValue is! String || idValue.isEmpty) {
      throw const FormatException('Invalid track id');
    }
    if (nameValue is! String) {
      throw const FormatException('Invalid track name');
    }
    if (startedAtValue is! String) {
      throw const FormatException('Invalid track start time');
    }
    if (endedAtValue != null && endedAtValue is! String) {
      throw const FormatException('Invalid track end time');
    }
    if (colorValue is! num || pointsValue is! List) {
      throw const FormatException('Invalid track data');
    }

    final startedAt = DateTime.tryParse(startedAtValue);
    final endedAt = endedAtValue == null
        ? null
        : DateTime.tryParse(endedAtValue as String);
    if (startedAt == null || (endedAtValue != null && endedAt == null)) {
      throw const FormatException('Invalid track dates');
    }

    final points = pointsValue.map((point) {
      if (point is! Map) {
        throw const FormatException('Invalid track point entry');
      }
      return TrackPoint.fromJson(Map<String, dynamic>.from(point));
    }).toList(growable: false);

    return Track(
      id: idValue,
      name: nameValue,
      startedAt: startedAt,
      endedAt: endedAt,
      colorValue: colorValue.toInt(),
      points: List<TrackPoint>.unmodifiable(points),
    );
  }
}
