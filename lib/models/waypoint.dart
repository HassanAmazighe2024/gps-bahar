/// A named geographic position saved by the user.
class Waypoint {
  const Waypoint({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final String name;
  final double latitude;
  final double longitude;

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory Waypoint.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final latitudeValue = json['latitude'];
    final longitudeValue = json['longitude'];

    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid waypoint id');
    }
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('Invalid waypoint name');
    }
    if (latitudeValue is! num || longitudeValue is! num) {
      throw const FormatException('Invalid waypoint coordinates');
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

    return Waypoint(
      id: id,
      name: name.trim(),
      latitude: latitude,
      longitude: longitude,
    );
  }
}
