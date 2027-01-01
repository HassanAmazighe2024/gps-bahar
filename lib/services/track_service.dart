import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/track.dart';

typedef TrackFileProvider = Future<File> Function();

/// Stores completed tracks as JSON and the active recording as an append-only
/// JSON-lines file. This avoids rewriting the entire saved history on every fix.
class TrackService extends ChangeNotifier {
  TrackService({
    TrackFileProvider? fileProvider,
    Future<void> Function()? onLocalChanged,
  })  : _fileProvider = fileProvider ?? _defaultTrackFile,
        _onLocalChanged = onLocalChanged;

  static const String _fileName = 'gps_bahar_tracks.json';
  static const double _earthRadiusMeters = 6371000;
  static const int _defaultColorValue = 0xFFFF0000;

  final TrackFileProvider _fileProvider;
  final Future<void> Function()? _onLocalChanged;
  final List<Track> _tracks = [];
  final Set<String> _deletedTrackIds = <String>{};
  Track? _activeTrack;
  List<TrackPoint>? _activePoints;
  int _selectedColorValue = _defaultColorValue;
  Future<void>? _loadFuture;
  Future<void> _writeQueue = Future<void>.value();
  bool _disposed = false;

  List<Track> get tracks => List<Track>.unmodifiable(_tracks);
  Set<String> get deletedTrackIds => Set<String>.unmodifiable(_deletedTrackIds);
  Track? get activeTrack => _activeTrack;
  bool get isRecording => _activeTrack != null;
  int get selectedColorValue => _selectedColorValue;

  static Future<File> _defaultTrackFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_fileName');
  }

  Future<File> _activeFile() async {
    final savedFile = await _fileProvider();
    return File('${savedFile.path}.active');
  }

  Future<void> load() {
    final existing = _loadFuture;
    if (existing != null) return existing;

    _loadFuture = _loadFromDisk().catchError(
      (Object error, StackTrace stackTrace) {
        _loadFuture = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    return _loadFuture!;
  }

  Future<void> _loadFromDisk() async {
    final file = await _fileProvider();
    final loadedTracks = <Track>[];
    var selectedColor = _defaultColorValue;

    if (await file.exists()) {
      final content = await file.readAsString();
      if (content.trim().isEmpty) {
        throw const FormatException('Saved track file is empty');
      }

      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid saved track data');
      }

      final rawTracks = decoded['tracks'] ?? const [];
      if (rawTracks is! List) {
        throw const FormatException('Saved track list is invalid');
      }

      loadedTracks.addAll(rawTracks.map((item) {
        if (item is! Map) {
          throw const FormatException('Invalid saved track entry');
        }
        return Track.fromJson(Map<String, dynamic>.from(item));
      }));

      final rawDeletedIds = decoded['deletedTrackIds'];
      if (rawDeletedIds is List) {
        _deletedTrackIds
          ..clear()
          ..addAll(rawDeletedIds.whereType<String>());
      }

      final rawColor = decoded['selectedColorValue'];
      if (rawColor != null && rawColor is! num) {
        throw const FormatException('Invalid selected track color');
      }
      if (rawColor is num) selectedColor = rawColor.toInt();
    }

    Track? activeTrack;
    List<TrackPoint>? restoredActivePoints;
    final activeFile = await _activeFile();
    if (await activeFile.exists()) {
      Track? activeHeader;
      Object? pendingFinalPointError;
      StackTrace? pendingFinalPointStack;
      var lineIndex = 0;

      // Parse the append-only log as a stream. Keep only the typed point list;
      // avoid retaining all text lines and intermediate JSON maps at once.
      await for (final line in activeFile
          .openRead()
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (lineIndex == 0) {
          if (line.trim().isEmpty) {
            throw const FormatException('Active track file is empty');
          }

          final rawHeader = jsonDecode(line);
          if (rawHeader is! Map ||
              rawHeader['type'] != 'track' ||
              rawHeader['track'] is! Map) {
            throw const FormatException('Invalid active track header');
          }

          final trackJson =
              Map<String, dynamic>.from(rawHeader['track'] as Map);
          activeHeader = Track.fromJson({
            ...trackJson,
            'points': const <Map<String, dynamic>>[],
          });
          if (!activeHeader.isRecording) {
            throw const FormatException('Active track has an end time');
          }
          restoredActivePoints = <TrackPoint>[];
        } else {
          // A malformed line is tolerated only if it is the final append.
          // If another line follows it, the log is corrupt in the middle.
          if (pendingFinalPointError != null) {
            Error.throwWithStackTrace(
              pendingFinalPointError,
              pendingFinalPointStack!,
            );
          }

          if (line.trim().isNotEmpty) {
            try {
              final rawPoint = jsonDecode(line);
              if (rawPoint is! Map) {
                throw const FormatException('Invalid active track point');
              }
              restoredActivePoints!.add(
                TrackPoint.fromJson(Map<String, dynamic>.from(rawPoint)),
              );
            } catch (error, stackTrace) {
              pendingFinalPointError = error;
              pendingFinalPointStack = stackTrace;
            }
          }
        }
        lineIndex++;
      }

      if (lineIndex == 0 || activeHeader == null) {
        throw const FormatException('Active track file is empty');
      }
      if (pendingFinalPointError != null) {
        // A sudden process termination can leave only the final append
        // incomplete. Keep all earlier, flushed GPS samples.
        debugPrint(
          'Ignoring an incomplete final track point: $pendingFinalPointError',
        );
      }

      activeTrack = activeHeader.copyWith(
        points: UnmodifiableListView<TrackPoint>(restoredActivePoints!),
      );

      // A crash after the completed-track file was written but before the
      // active log was deleted must not restore the same track twice.
      if (loadedTracks.any((track) => track.id == activeTrack!.id)) {
        activeTrack = null;
        restoredActivePoints = null;
        await activeFile.delete();
      }
    }

    _tracks
      ..clear()
      ..addAll(loadedTracks);
    _activePoints = restoredActivePoints;
    _activeTrack = activeTrack;
    _selectedColorValue = selectedColor;
    _notify();
  }

  Future<void> startRecording({
    required double latitude,
    required double longitude,
    required DateTime recordedAt,
  }) async {
    await load();
    if (_activeTrack != null) return;
    _validateCoordinates(latitude, longitude);

    final startedAt = recordedAt.toUtc();
    final activePoints = <TrackPoint>[
      TrackPoint(
        latitude: latitude,
        longitude: longitude,
        recordedAt: startedAt,
      ),
    ];
    _activePoints = activePoints;
    final active = Track(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: '',
      startedAt: startedAt,
      endedAt: null,
      colorValue: _selectedColorValue,
      points: UnmodifiableListView<TrackPoint>(activePoints),
    );

    _activeTrack = active;
    _notify();
    try {
      await _rewriteActiveFile(active);
    } catch (_) {
      _activeTrack = null;
      _activePoints = null;
      _notify();
      rethrow;
    }
  }

  Future<void> recordPosition({
    required double latitude,
    required double longitude,
    required DateTime recordedAt,
    required double accuracyMeters,
  }) async {
    await load();
    final active = _activeTrack;
    if (active == null) return;
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180 ||
        !accuracyMeters.isFinite ||
        accuracyMeters <= 0 ||
        // Do not let low-confidence fixes (often network-assisted or
        // multipath-affected near buildings) distort the recorded route.
        accuracyMeters > 50) {
      return;
    }

    final timestamp = recordedAt.toUtc();
    final lastPoint = active.points.isEmpty ? null : active.points.last;
    if (lastPoint != null) {
      if (timestamp.isBefore(lastPoint.recordedAt)) return;
      final elapsed = timestamp.difference(lastPoint.recordedAt);
      final distance = _distanceMeters(
        lastPoint.latitude,
        lastPoint.longitude,
        latitude,
        longitude,
      );

      // Reject only physically implausible GPS jumps. This is not map
      // matching: accepted coordinates remain the device's measured fixes.
      // The generous 40 m/s ceiling avoids imposing a road/route model and
      // leaves headroom for fast vessels while filtering stale position jumps.
      final elapsedSeconds = elapsed.inMilliseconds / 1000;
      final maximumPlausibleJump =
          math.max(100.0, elapsedSeconds * 40 + accuracyMeters * 2);
      if (distance > maximumPlausibleJump) return;

      // Ignore rapid GPS jitter while keeping a useful sample interval.
      if (elapsed < const Duration(seconds: 5) && distance < 10) return;
      if (distance < 3 && elapsed < const Duration(seconds: 30)) return;
    }

    final point = TrackPoint(
      latitude: latitude,
      longitude: longitude,
      recordedAt: timestamp,
    );
    final activePoints = _activePoints;
    if (activePoints == null) return;
    activePoints.add(point);
    // Keep the same read-only points view and replace only the Track wrapper.
    // This makes each accepted sample O(1) instead of copying the full history.
    _activeTrack = active.copyWith(points: active.points);
    _notify();

    try {
      await _appendActivePoint(point);
    } catch (_) {
      activePoints.remove(point);
      _activeTrack = active;
      _notify();
      rethrow;
    }
  }

  Future<Track> stopRecording({
    required String name,
    DateTime? endedAt,
  }) async {
    await load();
    final active = _activeTrack;
    if (active == null) {
      throw StateError('There is no active track recording');
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Track name cannot be empty');
    }

    final saved = active.copyWith(
      name: trimmedName,
      endedAt: (endedAt ?? DateTime.now()).toUtc(),
    );
    final activePoints = _activePoints;
    _tracks.insert(0, saved);
    _activeTrack = null;
    _activePoints = null;
    _notify();

    try {
      await _persistSavedTracks();
    } catch (_) {
      _tracks.removeWhere((track) => track.id == saved.id);
      _activeTrack = active;
      _activePoints = activePoints;
      _notify();
      rethrow;
    }

    final activeFile = await _activeFile();
    if (await activeFile.exists()) {
      try {
        await activeFile.delete();
      } catch (error) {
        // The completed-track file is authoritative; load() deduplicates any
        // leftover active file by ID on the next application start.
        debugPrint('Could not remove completed active track log: $error');
      }
    }
    return saved;
  }

  Future<void> setSelectedColor(int colorValue) async {
    await load();
    final previousColor = _selectedColorValue;
    final previousTrack = _activeTrack;
    _selectedColorValue = colorValue;
    if (previousTrack != null) {
      _activeTrack = previousTrack.copyWith(colorValue: colorValue);
    }
    _notify();

    try {
      await _persistSavedTracks();
      final active = _activeTrack;
      if (active != null) await _rewriteActiveFile(active);
    } catch (_) {
      _selectedColorValue = previousColor;
      _activeTrack = previousTrack;
      _notify();
      rethrow;
    }
  }

  Future<void> deleteTrack(String trackId) async {
    await load();
    final index = _tracks.indexWhere((track) => track.id == trackId);
    if (index < 0) return;
    final removed = _tracks.removeAt(index);
    final alreadyDeleted = _deletedTrackIds.contains(removed.id);
    _deletedTrackIds.add(removed.id);
    _notify();
    try {
      await _persistSavedTracks();
    } catch (_) {
      _tracks.insert(index, removed);
      if (!alreadyDeleted) _deletedTrackIds.remove(removed.id);
      _notify();
      rethrow;
    }
  }

  Future<void> deleteAllSavedTracks() async {
    await load();
    if (_tracks.isEmpty) return;
    final previousTracks = List<Track>.of(_tracks);
    final previousDeletedIds = Set<String>.of(_deletedTrackIds);
    _deletedTrackIds.addAll(previousTracks.map((track) => track.id));
    _tracks.clear();
    _notify();
    try {
      await _persistSavedTracks();
    } catch (_) {
      _tracks.addAll(previousTracks);
      _deletedTrackIds
        ..clear()
        ..addAll(previousDeletedIds);
      _notify();
      rethrow;
    }
  }

  Future<void> _persistSavedTracks() {
    final snapshot = jsonEncode({
      'version': 1,
      'selectedColorValue': _selectedColorValue,
      'tracks': _tracks.map((track) => track.toJson()).toList(),
      'deletedTrackIds': _deletedTrackIds.toList()..sort(),
    });

    return _enqueueWrite(() async {
      final file = await _fileProvider();
      await _writeAtomically(file, snapshot);
      await _onLocalChanged?.call();
    });
  }

  Future<void> reload() async {
    await flush();
    _loadFuture = null;
    _tracks.clear();
    _deletedTrackIds.clear();
    _activeTrack = null;
    _activePoints = null;
    _selectedColorValue = _defaultColorValue;
    await load();
  }

  Future<void> _rewriteActiveFile(Track track) {
    final header = jsonEncode({
      'type': 'track',
      'track': {
        'id': track.id,
        'name': track.name,
        'startedAt': track.startedAt.toIso8601String(),
        'endedAt': null,
        'colorValue': track.colorValue,
      },
    });
    final buffer = StringBuffer()
      ..writeln(header);
    for (final point in track.points) {
      buffer.writeln(jsonEncode(point.toJson()));
    }
    final snapshot = buffer.toString();

    return _enqueueWrite(() async {
      final file = await _activeFile();
      await _writeAtomically(file, snapshot);
    });
  }

  Future<void> _appendActivePoint(TrackPoint point) {
    final line = '${jsonEncode(point.toJson())}\n';
    return _enqueueWrite(() async {
      final file = await _activeFile();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        line,
        mode: FileMode.append,
        flush: true,
      );
    });
  }

  Future<void> _writeAtomically(File file, String content) async {
    await file.parent.create(recursive: true);
    final temporaryFile = File('${file.path}.tmp');
    await temporaryFile.writeAsString(content, flush: true);
    await temporaryFile.rename(file.path);
  }

  Future<void> _enqueueWrite(Future<void> Function() operation) {
    final nextWrite = _writeQueue.then<void>(
      (_) => operation(),
      onError: (Object _, StackTrace __) => operation(),
    );
    _writeQueue = nextWrite.catchError((Object error, StackTrace stackTrace) {
      debugPrint('Track storage queue error: $error');
    });
    return nextWrite;
  }

  Future<void> flush() => _writeQueue;

  double _distanceMeters(
    double latitude1,
    double longitude1,
    double latitude2,
    double longitude2,
  ) {
    final lat1 = latitude1 * math.pi / 180;
    final lat2 = latitude2 * math.pi / 180;
    final deltaLat = (latitude2 - latitude1) * math.pi / 180;
    final deltaLon = (longitude2 - longitude1) * math.pi / 180;
    final a = math.pow(math.sin(deltaLat / 2), 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.pow(math.sin(deltaLon / 2), 2);
    final boundedA = a.clamp(0.0, 1.0).toDouble();
    return 2 * _earthRadiusMeters * math.atan2(
      math.sqrt(boundedA),
      math.sqrt(1 - boundedA),
    );
  }

  void _validateCoordinates(double latitude, double longitude) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('Invalid GPS coordinates for track recording');
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
