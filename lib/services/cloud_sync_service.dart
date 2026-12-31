import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';

import '../models/track.dart';
import '../models/waypoint.dart';

class AccountDataOwnershipException implements Exception {
  const AccountDataOwnershipException(this.previousUid, this.currentUid);

  final String previousUid;
  final String currentUid;

  @override
  String toString() =>
      'Local data belongs to account $previousUid, not $currentUid.';
}

class CloudSyncResult {
  const CloudSyncResult({
    required this.waypointCount,
    required this.trackCount,
    required this.settingsRestored,
  });

  final int waypointCount;
  final int trackCount;
  final bool settingsRestored;
}

/// Local-first synchronization. The existing JSON files stay authoritative for
/// immediate app operation; Firestore stores per-user copies and completed
/// records only. The active track log and live GPS readings are never uploaded.
class CloudSyncService {
  CloudSyncService({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  // Resolve the default Firestore instance only when a signed-in user starts
  // a sync. This keeps local-only app startup independent of Firebase setup.

  static const String _pointsFileName = 'gps_bahar_points.json';
  static const String _tracksFileName = 'gps_bahar_tracks.json';
  static const String _settingsFileName = 'gps_bahar_settings.json';
  static const String _syncStateFileName = 'gps_bahar_sync_state.json';
  static const int _trackChunkSize = 300;
  static const int _batchLimit = 450;
  static const int _defaultTrackColor = 0xFFFF0000;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  Future<Directory> get _documentsDirectory =>
      getApplicationDocumentsDirectory();

  Future<File> _file(String name) async {
    final directory = await _documentsDirectory;
    return File('${directory.path}/$name');
  }

  Future<Map<String, dynamic>?> _readJsonIfPresent(File file) async {
    if (!await file.exists()) return null;
    final text = await file.readAsString();
    if (text.trim().isEmpty) {
      throw FormatException('Local sync file is empty: ${file.path}');
    }
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw FormatException('Local sync file is not a JSON object: ${file.path}');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> _writeJsonAtomically(File file, Map<String, dynamic> data) async {
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(data), flush: true);
    await temporary.rename(file.path);
  }

  Future<Map<String, dynamic>> _readSyncState() async {
    final file = await _file(_syncStateFileName);
    return await _readJsonIfPresent(file) ?? <String, dynamic>{};
  }

  Future<void> _writeSyncState(Map<String, dynamic> state) async {
    final file = await _file(_syncStateFileName);
    await _writeJsonAtomically(file, state);
  }

  Future<void> markLocalChanged(String category) async {
    if (!const {'waypoints', 'tracks', 'settings'}.contains(category)) return;
    final state = await _readSyncState();
    final dirty = Map<String, dynamic>.from(
      (state['dirty'] as Map?) ?? const <String, dynamic>{},
    );
    dirty[category] = true;
    state['dirty'] = dirty;
    await _writeSyncState(state);
  }

  Future<bool> canAutoSync(String uid) async {
    final state = await _readSyncState();
    return state['lastUid'] == uid && state['autoSyncEnabled'] == true;
  }

  Future<CloudSyncResult> sync({
    required String uid,
    bool allowAccountTransfer = false,
  }) async {
    if (uid.isEmpty) throw ArgumentError.value(uid, 'uid');

    final state = await _readSyncState();
    final previousUid = state['lastUid'];
    if (previousUid is String &&
        previousUid.isNotEmpty &&
        previousUid != uid &&
        !allowAccountTransfer) {
      throw AccountDataOwnershipException(previousUid, uid);
    }

    final dirty = Map<String, dynamic>.from(
      (state['dirty'] as Map?) ?? const <String, dynamic>{},
    );

    final pointsFile = await _file(_pointsFileName);
    final tracksFile = await _file(_tracksFileName);
    final settingsFile = await _file(_settingsFileName);

    final localPoints =
        await _readJsonIfPresent(pointsFile) ??
        <String, dynamic>{
          'waypoints': <dynamic>[],
          'selectedDestinationId': null,
          'deletedWaypointIds': <String>[],
        };
    final localTracks =
        await _readJsonIfPresent(tracksFile) ??
        <String, dynamic>{
          'version': 1,
          'selectedColorValue': _defaultTrackColor,
          'tracks': <dynamic>[],
          'deletedTrackIds': <String>[],
        };
    final localSettings = await _readJsonIfPresent(settingsFile);

    final userRef = _firestore.collection('users').doc(uid);
    final waypointCollection = userRef.collection('waypoints');
    final trackCollection = userRef.collection('tracks');
    final stateRef = userRef.collection('state').doc('current');
    final settingsRef = userRef.collection('settings').doc('current');

    // Use server reads for the first merge. If the device is offline and the
    // account has not been synchronized before, do not mistake an empty cache
    // for an empty cloud account and overwrite the user's remote data.
    final remoteWaypointsSnapshot =
        await waypointCollection.get(const GetOptions(source: Source.server));
    final remoteTracksSnapshot =
        await trackCollection.get(const GetOptions(source: Source.server));
    final remoteStateSnapshot =
        await stateRef.get(const GetOptions(source: Source.server));
    final remoteSettingsSnapshot =
        await settingsRef.get(const GetOptions(source: Source.server));

    final localWaypointList = _mapList(localPoints['waypoints'], 'waypoints')
        .map(Waypoint.fromJson)
        .toList(growable: false);
    final localWaypointIds = <String, Waypoint>{
      for (final waypoint in localWaypointList) waypoint.id: waypoint,
    };
    final localWaypointTombstones = _stringSet(
      localPoints['deletedWaypointIds'],
    );

    final remoteWaypointTombstones = <String>{};
    final remoteWaypoints = <String, Waypoint>{};
    for (final document in remoteWaypointsSnapshot.docs) {
      final data = document.data();
      if (data['deleted'] == true) {
        remoteWaypointTombstones.add(document.id);
        continue;
      }
      final waypointData = Map<String, dynamic>.from(data)
        ..remove('updatedAt')
        ..remove('deleted');
      remoteWaypoints[document.id] = Waypoint.fromJson(waypointData);
    }

    final deletedWaypointIds = <String>{
      ...localWaypointTombstones,
      ...remoteWaypointTombstones,
    };
    final mergedWaypoints = <String, Waypoint>{
      if (dirty['waypoints'] == true) ...remoteWaypoints,
      if (dirty['waypoints'] == true) ...localWaypointIds,
      if (dirty['waypoints'] != true) ...localWaypointIds,
      if (dirty['waypoints'] != true) ...remoteWaypoints,
    }..removeWhere((id, _) => deletedWaypointIds.contains(id));

    final localTrackList = _mapList(localTracks['tracks'], 'tracks')
        .map(Track.fromJson)
        .toList(growable: false);
    final localTrackIds = <String, Track>{
      for (final track in localTrackList) track.id: track,
    };
    final localTrackTombstones = _stringSet(localTracks['deletedTrackIds']);

    final remoteTrackTombstones = <String>{};
    final remoteTracks = <String, Track>{};
    for (final document in remoteTracksSnapshot.docs) {
      final header = document.data();
      if (header['deleted'] == true) {
        remoteTrackTombstones.add(document.id);
        continue;
      }

      final chunksSnapshot = await document.reference
          .collection('chunks')
          .get(const GetOptions(source: Source.server));
      final chunkDocuments = chunksSnapshot.docs.toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      final points = <Map<String, dynamic>>[];
      for (final chunk in chunkDocuments) {
        final rawPoints = chunk.data()['points'];
        if (rawPoints is! List) {
          throw FormatException('Invalid cloud track chunk: ${document.id}');
        }
        for (final rawPoint in rawPoints) {
          if (rawPoint is! Map) {
            throw FormatException('Invalid cloud track point: ${document.id}');
          }
          points.add(Map<String, dynamic>.from(rawPoint));
        }
      }

      final trackData = <String, dynamic>{
        'id': header['id'] ?? document.id,
        'name': header['name'],
        'startedAt': header['startedAt'],
        'endedAt': header['endedAt'],
        'colorValue': header['colorValue'],
        'points': points,
      };
      remoteTracks[document.id] = Track.fromJson(trackData);
    }

    final deletedTrackIds = <String>{
      ...localTrackTombstones,
      ...remoteTrackTombstones,
    };
    final mergedTracks = <String, Track>{
      if (dirty['tracks'] == true) ...remoteTracks,
      if (dirty['tracks'] == true) ...localTrackIds,
      if (dirty['tracks'] != true) ...localTrackIds,
      if (dirty['tracks'] != true) ...remoteTracks,
    }..removeWhere((id, _) => deletedTrackIds.contains(id));

    final remoteState = remoteStateSnapshot.data();
    final pointsAreDirty = dirty['waypoints'] == true;
    final tracksAreDirty = dirty['tracks'] == true;
    final settingsAreDirty = dirty['settings'] == true;

    final localDestination = localPoints['selectedDestinationId'];
    final cloudDestination = remoteState?['selectedDestinationId'];
    final selectedDestinationId = pointsAreDirty ||
            !remoteStateSnapshot.exists ||
            !(remoteState?.containsKey('selectedDestinationId') ?? false)
        ? localDestination
        : cloudDestination;

    final localTrackColor = localTracks['selectedColorValue'];
    final cloudTrackColor = remoteState?['selectedTrackColorValue'];
    final selectedTrackColor = tracksAreDirty ||
            !remoteStateSnapshot.exists ||
            !(remoteState?.containsKey('selectedTrackColorValue') ?? false)
        ? localTrackColor
        : cloudTrackColor;

    Map<String, dynamic> mergedSettings;
    final remoteSettings = remoteSettingsSnapshot.data();
    final remoteSettingsMap = remoteSettings?['settings'];
    if (!settingsAreDirty &&
        remoteSettingsSnapshot.exists &&
        remoteSettingsMap is Map) {
      mergedSettings = Map<String, dynamic>.from(remoteSettingsMap);
    } else {
      mergedSettings = localSettings ?? <String, dynamic>{};
    }

    final destinationIdIsValid = selectedDestinationId is String &&
        mergedWaypoints.containsKey(selectedDestinationId);
    final finalDestinationId =
        destinationIdIsValid ? selectedDestinationId as String : null;

    final finalPointsJson = <String, dynamic>{
      'waypoints': mergedWaypoints.values.map((item) => item.toJson()).toList(),
      'selectedDestinationId': finalDestinationId,
      'deletedWaypointIds': deletedWaypointIds.toList()..sort(),
    };
    final finalTracksJson = <String, dynamic>{
      'version': 1,
      'selectedColorValue': selectedTrackColor is num
          ? selectedTrackColor.toInt()
          : _defaultTrackColor,
      'tracks': mergedTracks.values.map((item) => item.toJson()).toList(),
      'deletedTrackIds': deletedTrackIds.toList()..sort(),
    };

    // Persist the merged local state before cloud writes. The app can continue
    // to read it even if a later network write fails.
    await _writeJsonAtomically(pointsFile, finalPointsJson);
    await _writeJsonAtomically(tracksFile, finalTracksJson);
    if (mergedSettings.isNotEmpty) {
      await _writeJsonAtomically(settingsFile, mergedSettings);
    }

    final writes = <_CloudWrite>[];

    for (final waypoint in mergedWaypoints.values) {
      writes.add(
        _CloudWrite(
          waypointCollection.doc(waypoint.id),
          <String, dynamic>{
            ...waypoint.toJson(),
            'deleted': false,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        ),
      );
    }
    for (final id in deletedWaypointIds) {
      writes.add(
        _CloudWrite(
          waypointCollection.doc(id),
          <String, dynamic>{
            'deleted': true,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        ),
      );
    }

    writes.add(
      _CloudWrite(
        stateRef,
        <String, dynamic>{
          'schemaVersion': 1,
          'selectedDestinationId': finalDestinationId,
          'selectedTrackColorValue': finalTracksJson['selectedColorValue'],
          'updatedAt': FieldValue.serverTimestamp(),
        },
      ),
    );

    writes.add(
      _CloudWrite(
        settingsRef,
        <String, dynamic>{
          'schemaVersion': 1,
          'settings': mergedSettings,
          'updatedAt': FieldValue.serverTimestamp(),
        },
      ),
    );

    for (final track in mergedTracks.values) {
      writes.add(
        _CloudWrite(
          trackCollection.doc(track.id),
          <String, dynamic>{
            'id': track.id,
            'name': track.name,
            'startedAt': track.startedAt.toIso8601String(),
            'endedAt': track.endedAt?.toIso8601String(),
            'colorValue': track.colorValue,
            'pointCount': track.points.length,
            'schemaVersion': 1,
            'deleted': false,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        ),
      );

      for (var start = 0; start < track.points.length; start += _trackChunkSize) {
        final end = (start + _trackChunkSize).clamp(0, track.points.length).toInt();
        final chunkPoints = track.points
            .sublist(start, end)
            .map((point) => point.toJson())
            .toList(growable: false);
        final chunkId = (start ~/ _trackChunkSize).toString().padLeft(6, '0');
        writes.add(
          _CloudWrite(
            trackCollection.doc(track.id).collection('chunks').doc(chunkId),
            <String, dynamic>{
              'points': chunkPoints,
              'schemaVersion': 1,
            },
          ),
        );
      }
    }

    for (final id in deletedTrackIds) {
      writes.add(
        _CloudWrite(
          trackCollection.doc(id),
          <String, dynamic>{
            'id': id,
            'deleted': true,
            'schemaVersion': 1,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        ),
      );
      final chunks = await trackCollection
          .doc(id)
          .collection('chunks')
          .get(const GetOptions(source: Source.server));
      for (final chunk in chunks.docs) {
        writes.add(_CloudWrite(chunk.reference, null, delete: true));
      }
    }

    await _commitWrites(writes);

    state
      ..['lastUid'] = uid
      ..['autoSyncEnabled'] = true
      ..['dirty'] = <String, bool>{
        'waypoints': false,
        'tracks': false,
        'settings': false,
      }
      ..['lastSuccessfulSyncAt'] = DateTime.now().toUtc().toIso8601String();
    await _writeSyncState(state);

    return CloudSyncResult(
      waypointCount: mergedWaypoints.length,
      trackCount: mergedTracks.length,
      settingsRestored: remoteSettingsSnapshot.exists && !settingsAreDirty,
    );
  }

  List<Map<String, dynamic>> _mapList(Object? value, String field) {
    if (value is! List) throw FormatException('Invalid local $field data.');
    return value.map((item) {
      if (item is! Map) throw FormatException('Invalid item in $field.');
      return Map<String, dynamic>.from(item);
    }).toList(growable: false);
  }

  Set<String> _stringSet(Object? value) {
    if (value is! List) return <String>{};
    return value.whereType<String>().toSet();
  }

  Future<void> _commitWrites(List<_CloudWrite> writes) async {
    for (var start = 0; start < writes.length; start += _batchLimit) {
      final batch = _firestore.batch();
      final end = (start + _batchLimit).clamp(0, writes.length).toInt();
      for (final write in writes.sublist(start, end)) {
        if (write.delete) {
          batch.delete(write.reference);
        } else {
          batch.set(write.reference, write.data!);
        }
      }
      await batch.commit();
    }
  }
}

class _CloudWrite {
  const _CloudWrite(this.reference, this.data, {this.delete = false});

  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic>? data;
  final bool delete;
}
