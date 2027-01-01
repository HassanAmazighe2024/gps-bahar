import 'mark_type.dart';

/// A named geographic position saved by the user.
class Waypoint {
  const Waypoint({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.note = '',
    this.createdAt,
    this.markType,
  });

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String note;
  final DateTime? createdAt;
  final MarkType? markType;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'note': note,
        'createdAt': createdAt?.toIso8601String(),
        'markType': markType?.name,
      };

  factory Waypoint.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final latitudeValue = json['latitude'];
    final longitudeValue = json['longitude'];
    final noteValue = json['note'];
    final createdAtValue = json['createdAt'];
    // Missing and unknown marker types remain untyped for backward compatibility.
    // The map UI may choose a visual fallback without mutating saved waypoint data.
    final markType = markTypeFromJson(json['markType']);

    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid waypoint id');
    }
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('Invalid waypoint name');
    }
    if (latitudeValue is! num || longitudeValue is! num) {
      throw const FormatException('Invalid waypoint coordinates');
    }
    if (noteValue != null && noteValue is! String) {
      throw const FormatException('Invalid waypoint note');
    }

    final latitude = latitudeValue.toDouble();
    final longitude = longitudeValue.toDouble();
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const FormatException('Waypoint coordinates are out of range');
    }

    DateTime? createdAt;
    if (createdAtValue != null) {
      if (createdAtValue is! String) {
        throw const FormatException('Invalid waypoint creation date');
      }
      createdAt = DateTime.tryParse(createdAtValue);
      if (createdAt == null) {
        throw const FormatException('Invalid waypoint creation date');
      }
    }

    return Waypoint(
      id: id,
      name: name.trim(),
      latitude: latitude,
      longitude: longitude,
      note: (noteValue as String?) ?? '',
      createdAt: createdAt,
      markType: markType ?? MarkType.flagRed,
    );
  }
}
