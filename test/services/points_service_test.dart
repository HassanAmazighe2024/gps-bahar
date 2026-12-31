import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/mark_type.dart';
import 'package:gps_bahar/models/waypoint.dart';
import 'package:gps_bahar/services/points_service.dart';

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;
  var notifications = 0;

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('gps_bahar_points_test_');
    notifications = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return temporaryDirectory.path;
      }
      throw MissingPluginException('Unsupported path_provider method: ${call.method}');
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('saved waypoint retains its selected mark icon after reload', () async {
    final service = PointsService();
    const waypoint = Waypoint(
      id: 'wp-mark',
      name: 'Rock mark',
      latitude: 23.7,
      longitude: -15.9,
      markType: MarkType.rocks,
    );

    await service.save(
      waypoints: const [waypoint],
      selectedDestinationId: null,
    );

    final restored = await service.load();
    expect(restored.waypoints.single.id, waypoint.id);
    expect(restored.waypoints.single.markType, MarkType.rocks);
  });

  test('saved waypoint deletions are retained as sync tombstones', () async {
    final service = PointsService(onLocalChanged: () async { notifications++; });
    const waypoint = Waypoint(
      id: 'wp-1',
      name: 'Fishing spot',
      latitude: 23.7,
      longitude: -15.9,
    );

    await service.save(
      waypoints: const [waypoint],
      selectedDestinationId: waypoint.id,
    );
    await service.save(
      waypoints: const [],
      selectedDestinationId: null,
    );

    final file = File('${temporaryDirectory.path}/gps_bahar_points.json');
    final saved = jsonDecode(await file.readAsString()) as Map;
    expect(saved['waypoints'], isEmpty);
    expect(saved['selectedDestinationId'], isNull);
    expect(saved['deletedWaypointIds'], contains(waypoint.id));
    expect(notifications, 2);
  });
}
