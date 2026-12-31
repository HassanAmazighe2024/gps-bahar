import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/services/navigation_export_service.dart';

const _pathProviderChannel =
    MethodChannel('plugins.flutter.io/path_provider');
const _downloadsChannel = MethodChannel('gps_bahar/downloads');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;
  late Map<String, String> exportedContents;
  late List<String> calls;

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('gps_bahar_export_test_');
    exportedContents = <String, String>{};
    calls = <String>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return temporaryDirectory.path;
      }
      throw MissingPluginException(call.method);
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_downloadsChannel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'requestAccess':
        case 'ensureFolder':
          return true;
        case 'exportTransferFiles':
          final arguments = Map<String, dynamic>.from(call.arguments as Map);
          final files = arguments['files'] as List;
          expect(files, hasLength(2));
          for (final raw in files) {
            final file = Map<String, dynamic>.from(raw as Map);
            exportedContents[file['fileName'] as String] =
                await File(file['sourcePath'] as String).readAsString();
          }
          return <String>[
            'content://downloads/json',
            'content://downloads/gpx',
          ];
        default:
          throw MissingPluginException(call.method);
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

  test('exports a combined JSON bundle and GPX waypoints and tracks',
      () async {
    final points = <String, dynamic>{
      'waypoints': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'wp-1',
          'name': 'Port & point',
          'latitude': 23.71,
          'longitude': -15.93,
          'note': 'safe <entry>',
          'createdAt': '2026-12-30T10:00:00Z',
          'markType': 'anchor',
        },
      ],
      'selectedDestinationId': 'wp-1',
      'deletedWaypointIds': <String>['wp-deleted'],
    };
    final tracks = <String, dynamic>{
      'selectedColorValue': 4294901760,
      'deletedTrackIds': <String>['track-deleted'],
      'tracks': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'track-1',
          'name': 'Coast route',
          'startedAt': '2026-12-30T10:00:00Z',
          'endedAt': '2026-12-30T10:04:00Z',
          'colorValue': 4294901760,
          'points': <Map<String, dynamic>>[
            <String, dynamic>{
              'latitude': 23.71,
              'longitude': -15.93,
              'recordedAt': '2026-12-30T10:00:00Z',
            },
            <String, dynamic>{
              'latitude': 23.72,
              'longitude': -15.94,
              'recordedAt': '2026-12-30T10:00:10Z',
            },
            <String, dynamic>{
              'latitude': 23.73,
              'longitude': -15.95,
              'recordedAt': '2026-12-30T10:03:00Z',
            },
          ],
        },
      ],
    };
    await File('${temporaryDirectory.path}/gps_bahar_points.json')
        .writeAsString(jsonEncode(points));
    await File('${temporaryDirectory.path}/gps_bahar_tracks.json')
        .writeAsString(jsonEncode(tracks));
    await File('${temporaryDirectory.path}/gps_bahar_tracks.json.active')
        .writeAsString('must not be included');

    final result = await NavigationExportService().exportToDownloads();

    expect(result.jsonUri, 'content://downloads/json');
    expect(result.gpxUri, 'content://downloads/gpx');
    expect(result.jsonFileName, endsWith('.json'));
    expect(result.gpxFileName, endsWith('.gpx'));
    expect(calls, <String>[
      'requestAccess',
      'ensureFolder',
      'exportTransferFiles',
    ]);

    final jsonName = result.jsonFileName;
    final gpxName = result.gpxFileName;
    final bundle = jsonDecode(exportedContents[jsonName]!) as Map;
    expect(bundle['format'], 'GPS_BAHAR_SYNC');
    expect(bundle['selectedDestinationId'], 'wp-1');
    expect(bundle['deletedWaypointIds'], <String>['wp-deleted']);
    expect(bundle['deletedTrackIds'], <String>['track-deleted']);
    expect(bundle['tracks'], hasLength(1));

    final gpx = exportedContents[gpxName]!;
    expect(gpx, contains('version="1.1"'));
    expect(gpx, contains('<wpt lat="23.7100000" lon="-15.9300000">'));
    expect(gpx, contains('Port &amp; point'));
    expect(gpx, contains('safe &lt;entry&gt;'));
    expect(gpx, contains('<gpsBahar:selectedDestinationId>wp-1'));
    expect(gpx, contains('<trk>'));
    expect(gpx, contains('<gpsBahar:id>track-1</gpsBahar:id>'));
    expect('<trkseg>'.allMatches(gpx).length, 2);
    expect('<trkpt '.allMatches(gpx).length, 3);
    expect(gpx, isNot(contains('must not be included')));
  });

  test('rejects invalid waypoint coordinates before writing to Downloads',
      () async {
    final points = <String, dynamic>{
      'waypoints': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'wp-bad',
          'name': 'Bad point',
          'latitude': 91,
          'longitude': 0,
          'note': '',
          'createdAt': null,
        },
      ],
    };
    await File('${temporaryDirectory.path}/gps_bahar_points.json')
        .writeAsString(jsonEncode(points));

    await expectLater(
      NavigationExportService().exportToDownloads(),
      throwsA(isA<FormatException>()),
    );
    expect(calls, isEmpty);
  });
}
