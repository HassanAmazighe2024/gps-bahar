import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/track.dart';
import 'package:gps_bahar/services/track_service.dart';

void main() {
  late Directory temporaryDirectory;
  late File trackFile;

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('gps_bahar_tracks_test_');
    trackFile = File('${temporaryDirectory.path}/gps_bahar_tracks.json');
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  TrackService createService() {
    return TrackService(fileProvider: () async => trackFile);
  }

  test('records, saves and restores a track after service recreation', () async {
    final service = createService();
    await service.load();

    final start = DateTime.utc(2026, 12, 30, 8);
    await service.startRecording(
      latitude: 23.7000,
      longitude: -15.9000,
      recordedAt: start,
    );
    await service.recordPosition(
      latitude: 23.7010,
      longitude: -15.9000,
      recordedAt: start.add(const Duration(seconds: 10)),
      accuracyMeters: 5,
    );

    final saved = await service.stopRecording(
      name: 'رحلة الصيد',
      endedAt: start.add(const Duration(minutes: 20)),
    );
    await service.flush();

    final restoredService = createService();
    await restoredService.load();

    expect(restoredService.isRecording, isFalse);
    expect(restoredService.tracks, hasLength(1));
    expect(restoredService.tracks.single.id, saved.id);
    expect(restoredService.tracks.single.name, 'رحلة الصيد');
    expect(restoredService.tracks.single.points, hasLength(2));

    await restoredService.deleteTrack(saved.id);
    expect(restoredService.tracks, isEmpty);
    final persisted = jsonDecode(await trackFile.readAsString()) as Map;
    expect(persisted['deletedTrackIds'], contains(saved.id));

    final afterDeleteService = createService();
    await afterDeleteService.load();
    expect(afterDeleteService.deletedTrackIds, contains(saved.id));

    afterDeleteService.dispose();
    service.dispose();
    restoredService.dispose();
  });

  test('restores an active recording after reopening the service', () async {
    final service = createService();
    await service.startRecording(
      latitude: 23.7000,
      longitude: -15.9000,
      recordedAt: DateTime.utc(2026, 12, 30, 8),
    );
    await service.flush();

    final restoredService = createService();
    await restoredService.load();

    expect(restoredService.isRecording, isTrue);
    expect(restoredService.activeTrack?.points, hasLength(1));
    final restoredPointsView = restoredService.activeTrack!.points;
    await restoredService.recordPosition(
      latitude: 23.7010,
      longitude: -15.9000,
      recordedAt: DateTime.utc(2026, 12, 30, 8, 0, 10),
      accuracyMeters: 5,
    );
    expect(
      identical(restoredService.activeTrack!.points, restoredPointsView),
      isTrue,
    );
    expect(restoredPointsView, hasLength(2));

    service.dispose();
    restoredService.dispose();
  });

  test(
    'appends active points without replacing the read-only points view',
    () async {
      final service = createService();
      final start = DateTime.utc(2026, 12, 30, 8);
      await service.startRecording(
        latitude: 23.7000,
        longitude: -15.9000,
        recordedAt: start,
      );

      final pointsView = service.activeTrack!.points;
      await service.recordPosition(
        latitude: 23.7010,
        longitude: -15.9000,
        recordedAt: start.add(const Duration(seconds: 10)),
        accuracyMeters: 5,
      );

      expect(identical(service.activeTrack!.points, pointsView), isTrue);
      expect(pointsView, hasLength(2));
      expect(
        () => pointsView.add(
          TrackPoint(
            latitude: 23.7020,
            longitude: -15.9000,
            recordedAt: start.add(const Duration(seconds: 20)),
          ),
        ),
        throwsUnsupportedError,
      );

      service.dispose();
    },
  );

  test('restores valid points and ignores only an incomplete final line', () async {
    final activeFile = File('${trackFile.path}.active');
    final startedAt = DateTime.utc(2026, 12, 30, 8);
    final header = jsonEncode({
      'type': 'track',
      'track': {
        'id': 'active-restore',
        'name': '',
        'startedAt': startedAt.toIso8601String(),
        'endedAt': null,
        'colorValue': 0xFFFF0000,
      },
    });
    final point = jsonEncode({
      'latitude': 23.7010,
      'longitude': -15.9000,
      'recordedAt': startedAt.add(const Duration(seconds: 10)).toIso8601String(),
    });
    await activeFile.writeAsString('$header\n$point\n{"latitude":');

    final service = createService();
    await service.load();

    expect(service.isRecording, isTrue);
    expect(service.activeTrack!.points, hasLength(1));
    expect(service.activeTrack!.points.single.latitude, 23.7010);
    service.dispose();
  });

  test('rejects a malformed point before the end of the active log', () async {
    final activeFile = File('${trackFile.path}.active');
    final startedAt = DateTime.utc(2026, 12, 30, 8);
    final header = jsonEncode({
      'type': 'track',
      'track': {
        'id': 'corrupt-active-restore',
        'name': '',
        'startedAt': startedAt.toIso8601String(),
        'endedAt': null,
        'colorValue': 0xFFFF0000,
      },
    });
    final point = jsonEncode({
      'latitude': 23.7010,
      'longitude': -15.9000,
      'recordedAt': startedAt.add(const Duration(seconds: 10)).toIso8601String(),
    });
    await activeFile.writeAsString('$header\n{invalid-json}\n$point\n');

    final service = createService();
    await expectLater(service.load(), throwsA(isA<FormatException>()));
    service.dispose();
  });

  test('only notifies sync after a completed track is saved', () async {
    var syncNotifications = 0;
    final service = TrackService(
      fileProvider: () async => trackFile,
      onLocalChanged: () async { syncNotifications++; },
    );

    await service.startRecording(
      latitude: 23.7000,
      longitude: -15.9000,
      recordedAt: DateTime.utc(2026, 12, 30, 8),
    );
    expect(syncNotifications, 0);

    await service.recordPosition(
      latitude: 23.7010,
      longitude: -15.9000,
      recordedAt: DateTime.utc(2026, 12, 30, 8, 0, 10),
      accuracyMeters: 5,
    );
    expect(syncNotifications, 0);

    await service.stopRecording(name: 'Completed');
    expect(syncNotifications, 1);
    service.dispose();
  });

  test('does not add inaccurate GPS samples', () async {
    final service = createService();
    await service.startRecording(
      latitude: 23.7000,
      longitude: -15.9000,
      recordedAt: DateTime.utc(2026, 12, 30, 8),
    );

    await service.recordPosition(
      latitude: 23.7010,
      longitude: -15.9000,
      recordedAt: DateTime.utc(2026, 12, 30, 8, 0, 10),
      accuracyMeters: 150,
    );

    expect(service.activeTrack?.points, hasLength(1));
    service.dispose();
  });
}
