import 'dart:io';

import 'package:dio_cache_interceptor_file_store/dio_cache_interceptor_file_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cache/flutter_map_cache.dart';
import 'package:path_provider/path_provider.dart';

/// Provides one persistent tile cache for every map screen in this app run.
///
/// Only requests made by the visible, interactive TileLayer are cached. This
/// service deliberately does not prefetch tiles or download offline regions.
class MapTileCacheService {
  MapTileCacheService._();

  static Future<TileProvider>? _tileProviderFuture;

  /// Reuses one provider/store so map rebuilds cannot create duplicate caches.
  static Future<TileProvider> get tileProvider =>
      _tileProviderFuture ??= _createTileProvider();

  static Future<TileProvider> _createTileProvider() async {
    try {
      final supportDirectory = await getApplicationSupportDirectory();
      final cacheDirectory = Directory(
        '${supportDirectory.path}${Platform.pathSeparator}map_tiles',
      );
      await cacheDirectory.create(recursive: true);

      // Keep the package's HTTP cache policy: honour Cache-Control, Expires,
      // ETag and related server directives. Do not force no-cache requests or
      // override OSM's response freshness with a custom maxStale value.
      final store = FileCacheStore(cacheDirectory.path);
      return CachedTileProvider(store: store);
    } catch (error, stackTrace) {
      // Storage initialization must never prevent GPS/map use. Fall back to
      // the normal network provider if the app-private cache is unavailable.
      debugPrint('GPS Bahar: persistent map cache unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
      return NetworkTileProvider();
    }
  }
}
