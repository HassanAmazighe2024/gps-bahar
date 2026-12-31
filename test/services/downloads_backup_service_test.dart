import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/services/downloads_backup_service.dart';

const _pathProviderChannel =
    MethodChannel('plugins.flutter.io/path_provider');
const _downloadsChannel = MethodChannel('gps_bahar/downloads');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;
  late List<MethodCall> downloadsCalls;

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('gps_bahar_downloads_test_');
    downloadsCalls = [];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return temporaryDirectory.path;
      }
      throw MissingPluginException(
        'Unsupported path_provider method: ${call.method}',
      );
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_downloadsChannel, (call) async {
      downloadsCalls.add(call);
      switch (call.method) {
        case 'requestAccess':
        case 'ensureFolder':
          return true;
        case 'exportFile':
          return 'content://downloads/test';
        default:
          throw MissingPluginException(
            'Unsupported Downloads method: ${call.method}',
          );
      }
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_pathProviderChannel, null)
      ..setMockMethodCallHandler(_downloadsChannel, null);
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('enables Downloads backup only after platform access is granted',
      () async {
    final service = DownloadsBackupService();

    await service.enable();

    expect(await service.isEnabled(), isTrue);
    expect(await service.wasDeclined(), isFalse);
    expect(
      downloadsCalls.map((call) => call.method),
      ['requestAccess', 'ensureFolder'],
    );
  });

  test('does not export navigation files before the user enables it',
      () async {
    final service = DownloadsBackupService();
    await service.exportAll();

    expect(downloadsCalls, isEmpty);
  });

  test('exports only existing waypoint and completed-track snapshots',
      () async {
    final pointsFile =
        File('${temporaryDirectory.path}/gps_bahar_points.json');
    final tracksFile =
        File('${temporaryDirectory.path}/gps_bahar_tracks.json');
    await pointsFile.writeAsString('{"waypoints":[]}');
    await tracksFile.writeAsString('{"tracks":[]}');

    final service = DownloadsBackupService();
    await service.enable();
    downloadsCalls.clear();

    await service.exportAll();

    final exports = downloadsCalls
        .where((call) => call.method == 'exportFile')
        .toList(growable: false);
    expect(exports, hasLength(2));
    expect(
      exports.map((call) => call.arguments['fileName']),
      ['gps_bahar_points.json', 'gps_bahar_tracks.json'],
    );
    expect(
      exports.map((call) => call.arguments['sourcePath']),
      [pointsFile.path, tracksFile.path],
    );
  });

  test('records a declined choice without requesting platform access',
      () async {
    final service = DownloadsBackupService();

    await service.markDeclined();

    expect(await service.wasDeclined(), isTrue);
    expect(await service.isEnabled(), isFalse);
    expect(downloadsCalls, isEmpty);
  });
}
