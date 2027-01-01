import 'package:maplibre/maplibre.dart' as ml;

/// Offline storage for the Open Waters Seamap style.
///
/// MapLibre maps and OfflineManager share one app-private native database.
/// Downloaded regions are therefore available to the live map without using
/// the legacy flutter_map tile cache.
class MapOfflineService {
  Future<ml.OfflineManager>? _managerFuture;

  static const String seamapStyleUrl =
      'https://tiles.openwaters.io/seamap/style.json';
  static const int ambientCacheLimitBytes = 256 * 1024 * 1024;
  static const double minimumZoom = 8;
  static const double maximumZoom = 14;

  Future<ml.OfflineManager> get _manager =>
      _managerFuture ??= _createManager();

  Future<ml.OfflineManager> _createManager() async {
    if (!ml.OfflineManager.isSupported) {
      throw UnsupportedError('MapLibre offline downloads are not supported.');
    }
    final manager = await ml.OfflineManager.createInstance();
    await manager.setMaximumAmbientCacheSize(
      bytes: ambientCacheLimitBytes,
    );
    return manager;
  }

  Future<List<ml.OfflineRegion>> listRegions() async =>
      (await _manager).listOfflineRegions();

  Future<ml.OfflineRegionStatus> getRegionStatus(int regionId) async =>
      (await _manager).getRegionStatus(regionId: regionId);

  Future<Stream<ml.DownloadProgress>> downloadRegion({
    required ml.GeoBox bounds,
    required String name,
  }) async {
    final manager = await _manager;
    return manager.downloadRegion(
      definition: ml.OfflineTilePyramidRegionDefinition(
        bounds: bounds,
        styleUrl: seamapStyleUrl,
        minZoom: minimumZoom,
        maxZoom: maximumZoom,
        pixelRatio: 1,
      ),
      metadata: {
        'name': name,
        'source': 'Open Waters Seamap',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<Stream<ml.DownloadProgress>> resumeRegion(int regionId) async =>
      (await _manager).resumeDownload(regionId: regionId);

  Future<void> deleteRegion(int regionId) async =>
      (await _manager).deleteRegion(regionId: regionId);

  Future<void> dispose() async {
    final managerFuture = _managerFuture;
    if (managerFuture == null) return;
    try {
      (await managerFuture).dispose();
    } catch (_) {
      // A failed initialization has no native resources to release.
    }
  }
}
