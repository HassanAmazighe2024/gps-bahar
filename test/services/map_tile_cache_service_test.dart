import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gps_bahar/services/map_tile_cache_service.dart';

void main() {
  test('map screens share one persistent tile-provider initialization', () async {
    final firstRequest = MapTileCacheService.tileProvider;
    final secondRequest = MapTileCacheService.tileProvider;

    expect(identical(firstRequest, secondRequest), isTrue);
    expect(await firstRequest, isA<TileProvider>());
  });
}
