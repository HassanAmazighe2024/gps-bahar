import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:maplibre/maplibre.dart' as ml;

import '../utils/app_text.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../models/track.dart';
import '../models/waypoint.dart';
import '../utils/coordinate_formatter.dart';
import '../utils/track_polyline_cache.dart';
import '../widgets/map/map_perspective.dart';
import '../widgets/map_markers/mark_icon.dart';
import '../widgets/gps_bar.dart';

/// صفحة الخريطة وفق تصميم DartPad، مع إبقاء مصدر الموقع والنقاط والوجهة
/// في HomePage حتى تبقى بيانات الملاحة مشتركة بين الصفحات.
@immutable
class MapPageLiveState {
  const MapPageLiveState({
    required this.currentPos,
    required this.destinationPos,
    required this.heading,
    required this.satellitesInUse,
    required this.gpsAccuracyMeters,
    required this.activeTrack,
    required this.displayedTrack,
    required this.isTracking,
    required this.trackColorValue,
  });

  final LatLng? currentPos;
  final LatLng? destinationPos;
  final double heading;
  final int? satellitesInUse;
  final double? gpsAccuracyMeters;
  final Track? activeTrack;
  final Track? displayedTrack;
  final bool isTracking;
  final int trackColorValue;
}

class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.onMapControllerChanged,
    required this.liveUpdates,
    required this.liveState,
    required this.waypoints,
    required this.onToggleTrack,
    required this.onTrackColorChanged,
    required this.onTrackTap,
    required this.onWaypointTap,
    required this.valueForField,
    required this.coordinateFormat,
    required this.onMapLongPress,
    required this.onPage,
    required this.onMenu,
    required this.onGoto,
    required this.onMark,
    required this.onMyLocation,
    this.onUserTap,
    this.initialCamera,
    this.onMapCameraChanged,
    this.onVisibleMapBoundsChanged,
  });

  final ValueChanged<ml.MapController?> onMapControllerChanged;
  final ml.CameraPosition? initialCamera;
  final ValueChanged<ml.CameraPosition>? onMapCameraChanged;
  final ValueChanged<ml.GeoBox?>? onVisibleMapBoundsChanged;
  final Listenable liveUpdates;
  final MapPageLiveState Function() liveState;
  final List<Waypoint> waypoints;
  final VoidCallback onToggleTrack;
  final ValueChanged<int> onTrackColorChanged;
  final ValueChanged<Track> onTrackTap;
  final ValueChanged<Waypoint> onWaypointTap;
  final String Function(String field) valueForField;
  final CoordinateFormat coordinateFormat;
  final void Function(LatLng position) onMapLongPress;
  final VoidCallback onPage;
  final VoidCallback onMenu;
  final VoidCallback onGoto;
  final VoidCallback onMark;
  final VoidCallback onMyLocation;
  final VoidCallback? onUserTap;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final GlobalKey _mapViewportKey = GlobalKey();
  final GlobalKey _mapLibreMapKey = GlobalKey();
  ml.MapController? _mapController;
  Track? _cachedDisplayedTrack;
  List<Polyline> _cachedDisplayedTrackPolylines = const [];
  final TrackPolylineCache _activeTrackPolylineCache = TrackPolylineCache();
  List<Waypoint>? _cachedWaypointSource;
  List<Marker> _cachedWaypointMarkers = const [];
  Track? _cachedEndpointDisplayedTrack;
  Track? _cachedEndpointActiveTrack;
  List<Marker> _cachedTrackEndpointMarkers = const [];
  List<String> fields = ['السرعة', 'المسافة', 'الاتجاه'];
  final List<String> options = [
    'السرعة',
    'المسافة',
    'الاتجاه',
    'الوقت',
    'خط العرض',
    'خط الطول',
    'الارتفاع',
    'العمق',
  ];

  void _choose(int index) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 240,
            margin: const EdgeInsets.only(bottom: 100),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: options.map((opt) {
                  final sel = fields[index] == opt;
                  return Directionality(
                    textDirection: TextDirection.ltr,
                    child: ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 18),
                    title: Text(
                      AppText.of(context, opt),
                      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: sel
                            ? const Color(0xFF7A8A99)
                            : Colors.black,
                      ),
                    ),
                    trailing: sel
                        ? const Icon(
                            Icons.check,
                            color: Color(0xFF7A8A99),
                            size: 20,
                          )
                        : null,
                    onTap: () {
                      setState(() => fields[index] = opt);
                      Navigator.pop(context);
                    },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _liveBuilder(
    Widget Function(BuildContext context, MapPageLiveState live) builder,
  ) {
    return AnimatedBuilder(
      animation: widget.liveUpdates,
      builder: (context, _) => builder(context, widget.liveState()),
    );
  }

  void _handleMapControllerChanged(ml.MapController? controller) {
    _mapController = controller;
    widget.onMapControllerChanged(controller);
    if (controller != null) _scheduleVisibleBoundsUpdate();
  }

  void _scheduleVisibleBoundsUpdate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateVisibleMapBounds();
    });
  }

  double _normalizeLongitude(double longitude) {
    final wrapped = ((longitude + 180) % 360 + 360) % 360;
    return wrapped - 180;
  }

  ml.GeoBox? _visibleMapBoundsFromViewport() {
    final controller = _mapController;
    final viewportContext = _mapViewportKey.currentContext;
    final mapContext = _mapLibreMapKey.currentContext;
    if (controller == null || viewportContext == null || mapContext == null) {
      return null;
    }

    final viewport = viewportContext.findRenderObject();
    final mapBox = mapContext.findRenderObject();
    if (viewport is! RenderBox ||
        mapBox is! RenderBox ||
        !viewport.hasSize ||
        !mapBox.hasSize) {
      return null;
    }

    // MapPerspectiveSurface scales and tilts the MapLibre widget. Convert the
    // four visible clip corners back into MapLibre's local screen coordinates
    // before asking its camera for geographic coordinates. This avoids
    // downloading the oversized off-screen part of the perspective surface.
    final width = viewport.size.width;
    final height = viewport.size.height;
    final globalCorners = <Offset>[
      viewport.localToGlobal(Offset.zero),
      viewport.localToGlobal(Offset(width, 0)),
      viewport.localToGlobal(Offset(width, height)),
      viewport.localToGlobal(Offset(0, height)),
    ];
    final mapCorners = globalCorners
        .map(mapBox.globalToLocal)
        .toList(growable: false);

    final coordinates = controller.toLngLats(mapCorners);
    if (coordinates.length != 4 ||
        coordinates.any(
          (point) =>
              !point.lon.isFinite ||
              !point.lat.isFinite ||
              point.lat < -90 ||
              point.lat > 90,
        )) {
      return null;
    }

    final latitudes = coordinates.map((point) => point.lat).toList();
    final south = latitudes.reduce((a, b) => a < b ? a : b);
    final north = latitudes.reduce((a, b) => a > b ? a : b);

    // Use the smallest circular longitude interval. This also handles areas
    // crossing the antimeridian (east < west), as GeoBox expects.
    final longitudes = coordinates
        .map((point) => ((point.lon + 180) % 360 + 360) % 360)
        .toList()
      ..sort();
    var largestGap = -1.0;
    var largestGapIndex = 0;
    for (var i = 0; i < longitudes.length; i++) {
      final next = i + 1 < longitudes.length
          ? longitudes[i + 1]
          : longitudes.first + 360;
      final gap = next - longitudes[i];
      if (gap > largestGap) {
        largestGap = gap;
        largestGapIndex = i;
      }
    }
    final west = _normalizeLongitude(
      longitudes[(largestGapIndex + 1) % longitudes.length] - 180,
    );
    final east = _normalizeLongitude(longitudes[largestGapIndex] - 180);

    if (!west.isFinite || !east.isFinite || !south.isFinite || !north.isFinite) {
      return null;
    }
    return ml.GeoBox(west: west, south: south, east: east, north: north);
  }

  void _updateVisibleMapBounds() {
    try {
      widget.onVisibleMapBoundsChanged?.call(_visibleMapBoundsFromViewport());
    } catch (error) {
      debugPrint('GPS Bahar: could not read visible map bounds: $error');
      widget.onVisibleMapBoundsChanged?.call(null);
    }
  }

  @override
  void dispose() {
    widget.onMapControllerChanged(null);
    super.dispose();
  }

  String _value(String field, MapPageLiveState live) {
    final value = widget.valueForField(field);
    if (field == 'المسافة' && value == '—') return '—';
    if (field == 'الاتجاه' && live.currentPos == null) return '—';
    return value;
  }

  Widget _box(int index, MapPageLiveState live) {
    return Expanded(
      child: GestureDetector(
        onLongPress: () => _choose(index),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                AppText.of(context, fields[index]),
                textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 5),
              Text(
                _value(fields[index], live),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coordinateCard(MapPageLiveState live) {
    final position = live.currentPos;
    final text = position == null
        ? '—\n—'
        : '${formatCoordinate(
            position.latitude,
            latitude: true,
            format: widget.coordinateFormat,
          )}\n'
            '${formatCoordinate(
              position.longitude,
              latitude: false,
              format: widget.coordinateFormat,
            )}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        text,
        textDirection: TextDirection.ltr,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2F3A44),
          height: 1.3,
        ),
      ),
    );
  }


  static const List<int> _trackColorValues = [
    0xFFFF0000,
    0xFFF28C28,
    0xFFFFFF00,
    0xFF008000,
    0xFF00FFFF,
    0xFF197BBF,
    0xFF800080,
    0xFF000000,
  ];

  List<Polyline> _mapPolylines(MapPageLiveState live) {
    final polylines = <Polyline>[];

    if (live.destinationPos != null && live.currentPos != null) {
      polylines.add(
        Polyline(
          points: [live.currentPos!, live.destinationPos!],
          color: Colors.red,
          strokeWidth: 3,
        ),
      );
    }

    if (!identical(_cachedDisplayedTrack, live.displayedTrack)) {
      _cachedDisplayedTrack = live.displayedTrack;
      _cachedDisplayedTrackPolylines =
          _buildTrackPolylines(live.displayedTrack);
    }
    polylines.addAll(_cachedDisplayedTrackPolylines);

    final activeTrack = live.activeTrack;
    if (activeTrack != null &&
        activeTrack.id != live.displayedTrack?.id) {
      polylines.addAll(_activeTrackPolylineCache.update(activeTrack));
    } else {
      _activeTrackPolylineCache.clear();
    }

    return polylines;
  }

  List<Marker> _liveMarkers(MapPageLiveState live) {
    final markers = <Marker>[];
    final destination = live.destinationPos;
    final current = live.currentPos;

    if (destination != null) {
      markers.add(
        Marker(
          point: destination,
          width: 52,
          height: 52,
          child: MapPerspectiveMarker(
            child: GestureDetector(
              onTap: () {
                final waypoint = _waypointAt(destination);
                if (waypoint != null) widget.onWaypointTap(waypoint);
              },
              onLongPress: () {
                final waypoint = _waypointAt(destination);
                if (waypoint != null) widget.onWaypointTap(waypoint);
              },
              child: const Icon(Icons.flag, color: Colors.red, size: 42),
            ),
          ),
        ),
      );
    }

    if (current != null) {
      markers.add(
        Marker(
          point: current,
          width: 36,
          height: 50,
          child: MapPerspectiveMarker(
            child: Transform.rotate(
              angle: live.heading * math.pi / 180,
              child: const CustomPaint(
                size: Size(36, 50),
                painter: ShipPainter(),
              ),
            ),
          ),
        ),
      );
    }

    return markers;
  }

  List<Polyline> _buildTrackPolylines(Track? track) {
    if (track == null || track.points.length < 2) return const [];

    final polylines = <Polyline>[];
    final color = Color(track.colorValue);
    var segment = <LatLng>[];
    DateTime? previousTime;

    for (final point in track.points) {
      if (previousTime != null &&
          point.recordedAt.difference(previousTime).inMinutes >= 2) {
        if (segment.length > 1) {
          polylines.add(
            Polyline(
              points: List<LatLng>.unmodifiable(segment),
              color: color,
              strokeWidth: 4,
            ),
          );
        }
        segment = <LatLng>[];
      }

      segment.add(LatLng(point.latitude, point.longitude));
      previousTime = point.recordedAt;
    }

    if (segment.length > 1) {
      polylines.add(
        Polyline(
          points: List<LatLng>.unmodifiable(segment),
          color: color,
          strokeWidth: 4,
        ),
      );
    }

    return List<Polyline>.unmodifiable(polylines);
  }

  List<Marker> _waypointMarkers() {
    if (identical(_cachedWaypointSource, widget.waypoints)) {
      return _cachedWaypointMarkers;
    }

    _cachedWaypointSource = widget.waypoints;
    _cachedWaypointMarkers = List<Marker>.unmodifiable(
      widget.waypoints.map(
        (waypoint) => Marker(
          point: LatLng(waypoint.latitude, waypoint.longitude),
          width: 60,
          height: 60,
          child: MapPerspectiveMarker(
            child: GestureDetector(
              key: ValueKey('savedWaypointMarker-${waypoint.id}'),
              onTap: () => widget.onWaypointTap(waypoint),
              onLongPress: () => widget.onWaypointTap(waypoint),
              child: Tooltip(
                message: waypoint.name,
                child: waypoint.markType == null
                    ? const Icon(
                        Icons.location_on,
                        color: Colors.blue,
                        size: 40,
                      )
                    : MarkIcon(waypoint.markType!, size: 40),
              ),
            ),
          ),
        ),
      ),
    );
    return _cachedWaypointMarkers;
  }

  List<Marker> _trackEndpointMarkers(MapPageLiveState live) {
    if (identical(_cachedEndpointDisplayedTrack, live.displayedTrack) &&
        identical(_cachedEndpointActiveTrack, live.activeTrack)) {
      return _cachedTrackEndpointMarkers;
    }

    _cachedEndpointDisplayedTrack = live.displayedTrack;
    _cachedEndpointActiveTrack = live.activeTrack;
    final markers = <Marker>[];
    final tracks = <Track>[
      if (live.displayedTrack != null) live.displayedTrack!,
      if (live.activeTrack != null &&
          live.activeTrack!.id != live.displayedTrack?.id)
        live.activeTrack!,
    ];

    for (final track in tracks) {
      if (track.points.isEmpty) continue;
      final first = track.points.first;
      final last = track.points.last;
      markers.add(
        Marker(
          point: LatLng(first.latitude, first.longitude),
          width: 30,
          height: 30,
          child: MapPerspectiveMarker(
            child: Icon(
              Icons.play_circle_fill,
              color: Color(track.colorValue),
              size: 25,
            ),
          ),
        ),
      );
      if (track.points.length > 1) {
        markers.add(
          Marker(
            point: LatLng(last.latitude, last.longitude),
            width: 32,
            height: 32,
            child: MapPerspectiveMarker(
              child: Icon(
                Icons.flag_circle,
                color: Color(track.colorValue),
                size: 27,
              ),
            ),
          ),
        );
      }
    }
    _cachedTrackEndpointMarkers = List<Marker>.unmodifiable(markers);
    return _cachedTrackEndpointMarkers;
  }

  double _distanceToTrackSegmentMeters(
    LatLng point,
    TrackPoint start,
    TrackPoint end,
  ) {
    const metersPerDegree = 111320.0;
    final longitudeScale =
        metersPerDegree * math.cos(point.latitude * math.pi / 180);
    final px = point.longitude * longitudeScale;
    final py = point.latitude * metersPerDegree;
    final ax = start.longitude * longitudeScale;
    final ay = start.latitude * metersPerDegree;
    final bx = end.longitude * longitudeScale;
    final by = end.latitude * metersPerDegree;
    final dx = bx - ax;
    final dy = by - ay;
    final lengthSquared = dx * dx + dy * dy;
    if (lengthSquared == 0) {
      return math.sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay));
    }

    final projection = (((px - ax) * dx + (py - ay) * dy) /
            lengthSquared)
        .clamp(0.0, 1.0);
    final nearestX = ax + projection * dx;
    final nearestY = ay + projection * dy;
    return math.sqrt(
      (px - nearestX) * (px - nearestX) +
          (py - nearestY) * (py - nearestY),
    );
  }

  bool _isNearTrack(LatLng position, Track track) {
    if (track.points.isEmpty) return false;
    if (track.points.length == 1) {
      final point = track.points.first;
      return _distanceToTrackSegmentMeters(
            position,
            point,
            point,
          ) <=
          40;
    }

    for (var index = 1; index < track.points.length; index++) {
      final start = track.points[index - 1];
      final end = track.points[index];
      if (end.recordedAt.difference(start.recordedAt).inMinutes >= 2) {
        continue;
      }
      if (_distanceToTrackSegmentMeters(position, start, end) <= 40) {
        return true;
      }
    }
    return false;
  }

  void _handleMapTap(LatLng position) {
    final live = widget.liveState();
    final tracks = <Track>[
      if (live.activeTrack != null) live.activeTrack!,
      if (live.displayedTrack != null &&
          live.displayedTrack!.id != live.activeTrack?.id)
        live.displayedTrack!,
    ];

    for (final track in tracks.reversed) {
      if (_isNearTrack(position, track)) {
        widget.onTrackTap(track);
        return;
      }
    }
  }

  Waypoint? _waypointAt(LatLng position) {
    for (final waypoint in widget.waypoints) {
      if ((waypoint.latitude - position.latitude).abs() < 0.000001 &&
          (waypoint.longitude - position.longitude).abs() < 0.000001) {
        return waypoint;
      }
    }
    return null;
  }

  void _chooseTrackColor() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: AppText.of(context, 'إغلاق الألوان'),
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return SafeArea(
          child: Align(
            alignment: Alignment.bottomRight,
            child: Container(
              width: 112,
              margin: const EdgeInsets.only(right: 20, bottom: 132),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade300),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (int col = 0; col < 2; col++)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int row = 0; row < 4; row++) ...[
                            Builder(
                              builder: (context) {
                                final index = col * 4 + row;
                                final selected =
                                    _trackColorValues[index] ==
                                    widget.liveState().trackColorValue;
                                return GestureDetector(
                                  onTap: () {
                                    widget.onTrackColorChanged(
                                      _trackColorValues[index],
                                    );
                                    Navigator.pop(dialogContext);
                                  },
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: Color(_trackColorValues[index]),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: selected
                                            ? const Color(0xFF2F3A44)
                                            : Colors.white,
                                        width: 3,
                                      ),
                                    ),
                                    child: selected
                                        ? Icon(
                                            Icons.check,
                                            color: Color(_trackColorValues[index]) ==
                                                    Colors.yellow
                                                ? const Color(0xFF2F3A44)
                                                : Colors.white,
                                            size: 18,
                                          )
                                        : null,
                                  ),
                                );
                              },
                            ),
                            if (row < 3) const SizedBox(height: 8),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Widget _trackButton(MapPageLiveState live) {
    final trackColor = Color(live.trackColorValue);
    return Container(
      width: 112,
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFFDDE3E8),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            GestureDetector(
              onTap: widget.onToggleTrack,
              child: Container(
                width: 40,
                height: 40,
                margin: const EdgeInsets.only(left: 6),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  live.isTracking ? Icons.pause : Icons.play_arrow,
                  color: const Color(0xFF2F3A44),
                  size: 24,
                ),
              ),
            ),
            GestureDetector(
              onTap: _chooseTrackColor,
              child: Container(
                width: 40,
                height: 40,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: trackColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF2F2F2),
      child: SafeArea(
        child: Column(
          children: [
            _liveBuilder(
              (context, live) => GpsBar(
                satellitesInUse: live.satellitesInUse,
                accuracyMeters: live.gpsAccuracyMeters,
                onUserTap: widget.onUserTap,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    _liveBuilder(
                      (context, live) => Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            _box(0, live),
                            const SizedBox(width: 10),
                            _box(1, live),
                            const SizedBox(width: 10),
                            _box(2, live),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: ClipRRect(
                          key: _mapViewportKey,
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(
                            children: [
                              MapPerspectiveSurface(
                                child: ml.MapLibreMap(
                                  key: _mapLibreMapKey,
                                  options: ml.MapOptions(
                                    style: ml.MapStyle.url(
                                      'https://tiles.openwaters.io/seamap/style.json',
                                    ),
                                    initCamera: widget.initialCamera?.toCameraUpdate() ??
                                        ml.CameraUpdate.position(
                                          center: ml.Geographic(
                                            lon: widget.liveState().currentPos?.longitude ??
                                                -15.9355,
                                            lat: widget.liveState().currentPos?.latitude ??
                                                23.7136,
                                          ),
                                          zoom: 13,
                                        ),
                                    maxPitch: const ml.PitchLimit.fixed(0),
                                    movements: const ml.MapMovements(
                                      rotate: false,
                                      pitch: false,
                                    ),
                                  ),
                                  onMapCreated: _handleMapControllerChanged,
                                  onStyleLoaded: (_) =>
                                      _scheduleVisibleBoundsUpdate(),
                                  onCameraMoveEnd: (event) {
                                    widget.onMapCameraChanged?.call(event.camera);
                                    _scheduleVisibleBoundsUpdate();
                                  },
                                  onResize: (_) => _scheduleVisibleBoundsUpdate(),
                                  onClick: (event) {
                                    _handleMapTap(
                                      LatLng(event.point.lat, event.point.lon),
                                    );
                                    _scheduleVisibleBoundsUpdate();
                                  },
                                  onLongClick: (event) => widget.onMapLongPress(
                                    LatLng(event.point.lat, event.point.lon),
                                  ),
                                  onError: (event) => debugPrint(
                                    'GPS Bahar MapLibre: ' +
                                        event.kind.toString() +
                                        ': ' +
                                        event.message,
                                  ),
                                  children: [
                                    FlutterMapAdapter(
                                      child: _liveBuilder(
                                        (context, live) => PolylineLayer(
                                          key: const ValueKey('livePolylineLayer'),
                                          polylines: _mapPolylines(live),
                                        ),
                                      ),
                                    ),
                                    FlutterMapAdapter(
                                      child: MarkerLayer(
                                        key: const ValueKey(
                                          'savedWaypointMarkerLayer',
                                        ),
                                        markers: _waypointMarkers(),
                                      ),
                                    ),
                                    FlutterMapAdapter(
                                      child: _liveBuilder(
                                        (context, live) => MarkerLayer(
                                          key: const ValueKey(
                                            'trackEndpointMarkerLayer',
                                          ),
                                          markers: _trackEndpointMarkers(live),
                                        ),
                                      ),
                                    ),
                                    FlutterMapAdapter(
                                      child: _liveBuilder(
                                        (context, live) => MarkerLayer(
                                          key: const ValueKey(
                                            'liveVesselMarkerLayer',
                                          ),
                                          markers: _liveMarkers(live),
                                        ),
                                      ),
                                    ),
                                    const ml.SourceAttribution(
                                      alignment: Alignment.bottomRight,
                                      padding: EdgeInsets.only(
                                        right: 122,
                                        bottom: 6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                child: Column(
                                  children: [
                                    const Text(
                                      'N',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2F3A44),
                                      ),
                                    ),
                                    CustomPaint(
                                      size: const Size(18, 24),
                                      painter: NorthTrianglePainter(),
                                    ),
                                  ],
                                ),
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.95),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                    ),
                                  ),
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    onPressed: widget.onMyLocation,
                                    icon: const Icon(
                                      Icons.my_location,
                                      size: 22,
                                      color: Color(0xFF2F3A44),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 12,
                                left: 1,
                                child: _liveBuilder(
                                  (context, live) => _coordinateCard(live),
                                ),
                              ),
                              Positioned(
                                bottom: 12,
                                right: 5,
                                child: _liveBuilder(
                                  (context, live) => _trackButton(live),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 8, bottom: 28),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF8A9BA8),
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.all(8),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                  key: const ValueKey('mapActionButtonsRow'),
                  children: [
                    Expanded(child: _btn('PAGE', Icons.layers_outlined, widget.onPage)),
                    Expanded(child: _btn('MENU', Icons.menu, widget.onMenu)),
                    Expanded(child: _btn('GOTO', Icons.place_outlined, widget.onGoto)),
                    Expanded(child: _btn('MARK', Icons.flag_outlined, widget.onMark)),
                  ],
                ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _btn(String label, IconData icon, VoidCallback onPressed) {
    return Container(
      height: 56,
      margin: const EdgeInsets.all(3),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFDDE3E8),
          foregroundColor: const Color(0xFF2F3A44),
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.12),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: const Color(0xFF2F3A44)),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF2F3A44),
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ShipPainter extends CustomPainter {
  const ShipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.42, h * 0.06)
      ..quadraticBezierTo(w * 0.50, 0, w * 0.58, h * 0.06)
      ..cubicTo(w * 0.68, h * 0.32, w * 0.86, h * 0.62, w * 0.96, h * 0.88)
      ..quadraticBezierTo(w, h, w * 0.88, h)
      ..lineTo(w * 0.12, h)
      ..quadraticBezierTo(0, h, w * 0.04, h * 0.88)
      ..cubicTo(w * 0.14, h * 0.62, w * 0.32, h * 0.32, w * 0.42, h * 0.06)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF197BBF)
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class NorthTrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF2F3A44));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
