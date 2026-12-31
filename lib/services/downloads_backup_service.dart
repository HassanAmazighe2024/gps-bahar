import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Keeps user-readable copies of saved navigation data in Downloads/GPS Bahar.
///
/// The app-private files remain the durable source while a track is being
/// recorded. Only the saved waypoint and completed-track JSON snapshots are
/// copied to shared Downloads, so GPS sampling never waits on MediaStore.
class DownloadsBackupService {
  DownloadsBackupService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('gps_bahar/downloads');

  static const String _stateFileName = 'gps_bahar_downloads_backup.json';
  static const List<String> _navigationFiles = [
    'gps_bahar_points.json',
    'gps_bahar_tracks.json',
  ];

  final MethodChannel _channel;
  Future<void> _exportQueue = Future<void>.value();

  Future<File> _stateFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_stateFileName');
  }

  Future<Map<String, dynamic>> _readState() async {
    final file = await _stateFile();
    if (!await file.exists()) return <String, dynamic>{};
    final text = await file.readAsString();
    if (text.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw const FormatException('Invalid Downloads backup state');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> _writeState(Map<String, dynamic> state) async {
    final file = await _stateFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(state), flush: true);
  }

  Future<bool> isEnabled() async {
    return (await _readState())['enabled'] == true;
  }

  Future<bool> wasDeclined() async {
    return (await _readState())['declined'] == true;
  }

  Future<void> markDeclined() async {
    final state = await _readState();
    state
      ..['enabled'] = false
      ..['declined'] = true;
    await _writeState(state);
  }

  /// Requests legacy Android storage permission only where Android requires it.
  /// Android 10+ uses MediaStore and does not need broad storage permission.
  Future<void> enable() async {
    final granted =
        await _channel.invokeMethod<bool>('requestAccess') ?? false;
    if (!granted) {
      throw const DownloadsAccessDeniedException();
    }

    await _channel.invokeMethod<bool>('ensureFolder');
    final state = await _readState();
    state
      ..['enabled'] = true
      ..['declined'] = false;
    await _writeState(state);
  }

  Future<void> exportFile(String fileName) {
    if (!_navigationFiles.contains(fileName)) {
      return Future<void>.error(
        ArgumentError.value(fileName, 'fileName', 'Unsupported backup file'),
      );
    }

    final operation = _exportQueue.then((_) => _exportFileNow(fileName));
    // Keep the queue usable after a failed export, while returning the error
    // to the caller that requested this particular snapshot.
    _exportQueue = operation.catchError((Object error, StackTrace stackTrace) {
      debugPrint('Downloads backup queue operation failed: $error');
    });
    return operation;
  }

  Future<void> _exportFileNow(String fileName) async {
    if (!await isEnabled()) return;

    final directory = await getApplicationDocumentsDirectory();
    final source = File('${directory.path}/$fileName');
    if (!await source.exists()) return;

    await _channel.invokeMethod<String>(
      'exportFile',
      <String, Object>{
        'sourcePath': source.path,
        'fileName': fileName,
        'mimeType': 'application/json',
      },
    );
  }

  /// Exports existing local records, including data created before consent.
  Future<void> exportAll() async {
    for (final fileName in _navigationFiles) {
      await exportFile(fileName);
    }
  }
}

class DownloadsAccessDeniedException implements Exception {
  const DownloadsAccessDeniedException();

  @override
  String toString() => 'Downloads folder access was not granted.';
}
