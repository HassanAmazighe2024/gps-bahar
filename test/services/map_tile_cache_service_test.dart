import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gps_bahar/services/map_tile_cache_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('map screens share one persistent tile-provider initialization', () async {
    final cacheDirectory = await Directory.systemTemp.createTemp(
      'gps-bahar-tile-cache-test-',
    );
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        null,
      );
      await cacheDirectory.delete(recursive: true);
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async {
        if (call.method == 'getApplicationSupportDirectory') {
          return cacheDirectory.path;
        }
        throw MissingPluginException('Unexpected method: ${call.method}');
      },
    );

    final firstRequest = MapTileCacheService.tileProvider;
    final secondRequest = MapTileCacheService.tileProvider;

    expect(identical(firstRequest, secondRequest), isTrue);
    expect(await firstRequest, isA<TileProvider>());
  });
}
