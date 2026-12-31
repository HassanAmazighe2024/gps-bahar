import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/waypoint.dart';

class PointsSnapshot {
  const PointsSnapshot({
    required this.waypoints,
    required this.selectedDestinationId,
  });

  final List<Waypoint> waypoints;
  final String? selectedDestinationId;
}

/// Stores named waypoints and the selected GOTO destination in app documents.
class PointsService {
  const PointsService({this.onLocalChanged});

  final Future<void> Function()? onLocalChanged;

  static const String _fileName = 'gps_bahar_points.json';

  Future<File> _dataFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_fileName');
  }

  Future<PointsSnapshot> load() async {
    final file = await _dataFile();
    if (!await file.exists()) {
      return const PointsSnapshot(
        waypoints: [],
        selectedDestinationId: null,
      );
    }

    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      throw const FormatException('Saved waypoint file is empty');
    }

    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid saved waypoint data');
    }

    final rawWaypoints = decoded['waypoints'];
    if (rawWaypoints is! List) {
      throw const FormatException('Saved waypoint list is missing');
    }

    final waypoints = rawWaypoints.map((item) {
      if (item is! Map) {
        throw const FormatException('Invalid saved waypoint entry');
      }
      return Waypoint.fromJson(Map<String, dynamic>.from(item));
    }).toList(growable: false);

    final selectedId = decoded['selectedDestinationId'];
    if (selectedId != null && selectedId is! String) {
      throw const FormatException('Invalid saved destination id');
    }

    return PointsSnapshot(
      waypoints: List<Waypoint>.unmodifiable(waypoints),
      selectedDestinationId: selectedId as String?,
    );
  }

  Future<void> save({
    required List<Waypoint> waypoints,
    required String? selectedDestinationId,
  }) async {
    final file = await _dataFile();
    final deletedIds = <String>{};
    if (await file.exists()) {
      final previousText = await file.readAsString();
      if (previousText.trim().isNotEmpty) {
        final previousJson = jsonDecode(previousText);
        if (previousJson is Map) {
          final previousIds = previousJson['waypoints'];
          if (previousIds is List) {
            for (final item in previousIds) {
              if (item is Map && item['id'] is String) {
                deletedIds.add(item['id'] as String);
              }
            }
          }
          final oldTombstones = previousJson['deletedWaypointIds'];
          if (oldTombstones is List) {
            deletedIds.addAll(oldTombstones.whereType<String>());
          }
        }
      }
    }
    final currentIds = waypoints.map((waypoint) => waypoint.id).toSet();
    deletedIds.removeAll(currentIds);

    final content = jsonEncode({
      'waypoints': waypoints.map((waypoint) => waypoint.toJson()).toList(),
      'selectedDestinationId': selectedDestinationId,
      'deletedWaypointIds': deletedIds.toList()..sort(),
    });
    await file.writeAsString(content, flush: true);
    await onLocalChanged?.call();
  }
}
