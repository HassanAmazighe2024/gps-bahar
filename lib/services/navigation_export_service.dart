import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class NavigationExportResult {
  const NavigationExportResult({
    required this.jsonUri,
    required this.gpxUri,
    required this.jsonFileName,
    required this.gpxFileName,
  });

  final String jsonUri;
  final String gpxUri;
  final String jsonFileName;
  final String gpxFileName;
}

/// Creates a combined GPS Bahar sync JSON and a standards-compliant GPX file.
/// Only durable waypoint and completed-track snapshots are exported; the
/// append-only active-track journal is intentionally excluded.
class NavigationExportService {
  NavigationExportService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('gps_bahar/downloads');

  static const int _maxFileBytes = 80 * 1024 * 1024;
  final MethodChannel _channel;

  Future<NavigationExportResult> exportToDownloads() async {
    final documents = await getApplicationDocumentsDirectory();
    final points = await _readMap(
      File('${documents.path}/gps_bahar_points.json'),
    );
    final trackData = await _readMap(
      File('${documents.path}/gps_bahar_tracks.json'),
    );

    final waypoints = _readList(points, 'waypoints');
    final tracks = _readList(trackData, 'tracks');
    final now = DateTime.now();
    final exportedAt = now.toUtc();
    final stamp = _fileStamp(now);
    final stem = 'GPS_Bahar_${stamp}';

    final bundle = <String, dynamic>{
      'format': 'GPS_BAHAR_SYNC',
      'version': 1,
      'exportedAtUtc': exportedAt.toIso8601String(),
      'waypoints': waypoints,
      'selectedDestinationId': points['selectedDestinationId'],
      'deletedWaypointIds': _readList(points, 'deletedWaypointIds'),
      'tracks': tracks,
      'selectedColorValue': trackData['selectedColorValue'] ?? 0xFFFF0000,
      'deletedTrackIds': _readList(trackData, 'deletedTrackIds'),
    };

    final jsonContents = const JsonEncoder.withIndent('  ').convert(bundle);
    final gpxContents = buildGpx(
      waypoints: waypoints,
      tracks: tracks,
      exportedAt: exportedAt,
      selectedDestinationId: points['selectedDestinationId'] as String?,
    );

    final temporaryDirectory =
        Directory('${documents.path}/.gps_bahar_transfer_export');
    await temporaryDirectory.create(recursive: true);
    final jsonFile = File('${temporaryDirectory.path}/$stem.json');
    final gpxFile = File('${temporaryDirectory.path}/$stem.gpx');

    try {
      await jsonFile.writeAsString(jsonContents, flush: true);
      await gpxFile.writeAsString(gpxContents, flush: true);
      if (await jsonFile.length() > _maxFileBytes ||
          await gpxFile.length() > _maxFileBytes) {
        throw const FormatException('Export file exceeds 80 MB');
      }

      final granted =
          await _channel.invokeMethod<bool>('requestAccess') ?? false;
      if (!granted) {
        throw const NavigationExportAccessDeniedException();
      }
      final folderReady =
          await _channel.invokeMethod<bool>('ensureFolder') ?? false;
      if (!folderReady) {
        throw const FileSystemException(
          'Could not create Downloads/GPS Bahar',
        );
      }

      final exported = await _channel.invokeMethod<List<dynamic>>(
        'exportTransferFiles',
        <String, Object>{
          'files': <Map<String, String>>[
            <String, String>{
              'sourcePath': jsonFile.path,
              'fileName': '$stem.json',
              'mimeType': 'application/json',
            },
            <String, String>{
              'sourcePath': gpxFile.path,
              'fileName': '$stem.gpx',
              'mimeType': 'application/gpx+xml',
            },
          ],
        },
      );

      if (exported == null || exported.length != 2) {
        throw const FileSystemException(
          'Android did not confirm both exported files',
        );
      }

      return NavigationExportResult(
        jsonUri: exported[0].toString(),
        gpxUri: exported[1].toString(),
        jsonFileName: '$stem.json',
        gpxFileName: '$stem.gpx',
      );
    } finally {
      if (await jsonFile.exists()) await jsonFile.delete();
      if (await gpxFile.exists()) await gpxFile.delete();
      if (await temporaryDirectory.exists()) {
        final remainingFiles = await temporaryDirectory.list().toList();
        if (remainingFiles.isEmpty) {
          await temporaryDirectory.delete();
        }
      }
    }
  }

  static String buildGpx({
    required List<dynamic> waypoints,
    required List<dynamic> tracks,
    required DateTime exportedAt,
    String? selectedDestinationId,
  }) {
    final output = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
        '<gpx version="1.1" creator="GPS Bahar" '
        'xmlns="http://www.topografix.com/GPX/1/1" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xmlns:gpsBahar="https://gpsbahar.app/xmlns/gpx/1" '
        'xsi:schemaLocation="http://www.topografix.com/GPX/1/1 '
        'http://www.topografix.com/GPX/1/1/gpx.xsd">',
      )
      ..writeln('<metadata>')
      ..writeln('<name>GPS Bahar navigation export</name>')
      ..writeln('<time>${_dateTime(exportedAt)}</time>')
      ..writeln('<extensions>');
    if (selectedDestinationId != null &&
        selectedDestinationId.isNotEmpty) {
      output.writeln(
        '<gpsBahar:selectedDestinationId>${_xml(selectedDestinationId)}'
        '</gpsBahar:selectedDestinationId>',
      );
    }
    output
      ..writeln('</extensions>')
      ..writeln('</metadata>');

    for (var index = 0; index < waypoints.length; index++) {
      final raw = waypoints[index];
      if (raw is! Map) {
        throw FormatException('Invalid waypoint at index $index');
      }
      final waypoint = Map<String, dynamic>.from(raw);
      final latitude = _coordinate(waypoint['latitude'], -90, 90);
      final longitude = _coordinate(waypoint['longitude'], -180, 180);
      final name = waypoint['name'];
      if (name is! String || name.trim().isEmpty) {
        throw FormatException('Waypoint name is missing at index $index');
      }
      final note = waypoint['note'];
      if (note != null && note is! String) {
        throw FormatException('Waypoint note is invalid at index $index');
      }
      final createdAt = _optionalDate(waypoint['createdAt']);

      output.write(
        '<wpt lat="${_coordinateText(latitude)}" '
        'lon="${_coordinateText(longitude)}">',
      );
      if (createdAt != null) {
        output.write('<time>${_dateTime(createdAt)}</time>');
      }
      output.write('<name>${_xml(name)}</name>');
      if ((note as String?)?.isNotEmpty == true) {
        output.write('<desc>${_xml(note as String)}</desc>');
      }
      output.write('<extensions>');
      final id = waypoint['id'];
      if (id is String && id.isNotEmpty) {
        output.write('<gpsBahar:id>${_xml(id)}</gpsBahar:id>');
      }
      final markType = waypoint['markType'];
      if (markType is String && markType.isNotEmpty) {
        output.write(
          '<gpsBahar:markType>${_xml(markType)}</gpsBahar:markType>',
        );
      }
      output
        ..write('</extensions>')
        ..writeln('</wpt>');
    }

    for (var index = 0; index < tracks.length; index++) {
      final raw = tracks[index];
      if (raw is! Map) {
        throw FormatException('Invalid track at index $index');
      }
      final track = Map<String, dynamic>.from(raw);
      // An active recording is never exported from the durable track list.
      if (track['endedAt'] == null) continue;

      final id = track['id'];
      final name = track['name'];
      final startedAt = _requiredDate(track['startedAt']);
      final endedAt = _requiredDate(track['endedAt']);
      if (id is! String || id.isEmpty || name is! String) {
        throw FormatException('Track metadata is invalid at index $index');
      }
      if (endedAt.isBefore(startedAt)) {
        throw FormatException('Track end precedes its start at index $index');
      }
      final rawPoints = track['points'];
      if (rawPoints is! List) {
        throw FormatException('Track points are missing at index $index');
      }

      final points = <({double latitude, double longitude, DateTime time})>[];
      DateTime? previousTime;
      for (var pointIndex = 0; pointIndex < rawPoints.length; pointIndex++) {
        final rawPoint = rawPoints[pointIndex];
        if (rawPoint is! Map) {
          throw FormatException(
            'Invalid track point at track $index, point $pointIndex',
          );
        }
        final point = Map<String, dynamic>.from(rawPoint);
        final latitude = _coordinate(point['latitude'], -90, 90);
        final longitude = _coordinate(point['longitude'], -180, 180);
        final time = _requiredDate(point['recordedAt']);
        if (previousTime != null && time.isBefore(previousTime)) {
          throw FormatException(
            'Track timestamps are out of order at track $index',
          );
        }
        previousTime = time;
        points.add((
          latitude: latitude,
          longitude: longitude,
          time: time,
        ));
      }

      output
        ..writeln('<trk>')
        ..writeln('<name>${_xml(name)}</name>')
        ..writeln('<extensions>')
        ..writeln('<gpsBahar:id>${_xml(id)}</gpsBahar:id>')
        ..writeln('<gpsBahar:startedAt>${_dateTime(startedAt)}</gpsBahar:startedAt>')
        ..writeln('<gpsBahar:endedAt>${_dateTime(endedAt)}</gpsBahar:endedAt>');
      final colorValue = track['colorValue'];
      if (colorValue is num) {
        output.writeln(
          '<gpsBahar:colorValue>${colorValue.toInt()}</gpsBahar:colorValue>',
        );
      }
      output.writeln('</extensions>');

      var segment = <({double latitude, double longitude, DateTime time})>[];
      DateTime? segmentLastTime;
      void writeSegment() {
        if (segment.isEmpty) return;
        output.writeln('<trkseg>');
        for (final point in segment) {
          output
            ..write(
              '<trkpt lat="${_coordinateText(point.latitude)}" '
              'lon="${_coordinateText(point.longitude)}">',
            )
            ..write('<time>${_dateTime(point.time)}</time>')
            ..writeln('</trkpt>');
        }
        output.writeln('</trkseg>');
        segment = [];
      }

      for (final point in points) {
        if (segmentLastTime != null &&
            point.time.difference(segmentLastTime) >=
                const Duration(minutes: 2)) {
          writeSegment();
        }
        segment.add(point);
        segmentLastTime = point.time;
      }
      writeSegment();
      output.writeln('</trk>');
    }

    output.writeln('</gpx>');
    return output.toString();
  }

  static Future<Map<String, dynamic>> _readMap(File file) async {
    if (!await file.exists()) return <String, dynamic>{};
    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      throw FormatException('Saved navigation data is empty: ${file.path}');
    }
    final decoded = jsonDecode(content);
    if (decoded is! Map) {
      throw FormatException('Invalid saved navigation data: ${file.path}');
    }
    return Map<String, dynamic>.from(decoded);
  }

  static List<dynamic> _readList(
    Map<String, dynamic> source,
    String key,
  ) {
    final value = source[key];
    if (value == null) return const <dynamic>[];
    if (value is! List) {
      throw FormatException('Invalid navigation list: $key');
    }
    return List<dynamic>.unmodifiable(value);
  }

  static double _coordinate(dynamic value, double minimum, double maximum) {
    if (value is! num) {
      throw const FormatException('A coordinate is not numeric');
    }
    final coordinate = value.toDouble();
    if (!coordinate.isFinite ||
        coordinate < minimum ||
        coordinate > maximum) {
      throw const FormatException('A coordinate is outside its valid range');
    }
    return coordinate;
  }

  static String _coordinateText(double value) => value.toStringAsFixed(7);

  static DateTime _requiredDate(dynamic value) {
    if (value is! String) {
      throw const FormatException('A required navigation timestamp is missing');
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null) {
      throw const FormatException('A navigation timestamp is invalid');
    }
    return parsed;
  }

  static DateTime? _optionalDate(dynamic value) {
    if (value == null) return null;
    return _requiredDate(value);
  }

  static String _dateTime(DateTime value) => value.toUtc().toIso8601String();

  static String _xml(String value) {
    final validCharacters = String.fromCharCodes(value.runes.where((rune) =>
        rune == 0x9 ||
        rune == 0xA ||
        rune == 0xD ||
        (rune >= 0x20 && rune <= 0xD7FF) ||
        (rune >= 0xE000 && rune <= 0xFFFD) ||
        (rune >= 0x10000 && rune <= 0x10FFFF)));
    return validCharacters
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _fileStamp(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    String three(int number) => number.toString().padLeft(3, '0');
    return '${value.year}${two(value.month)}${two(value.day)}_'
        '${two(value.hour)}${two(value.minute)}${two(value.second)}_'
        '${three(value.millisecond)}';
  }
}

class NavigationExportAccessDeniedException implements Exception {
  const NavigationExportAccessDeniedException();

  @override
  String toString() => 'Downloads access was not granted.';
}
