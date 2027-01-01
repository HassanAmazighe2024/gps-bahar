import 'package:flutter_map/flutter_map.dart' show MarkerLayer;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    as mlpi;
// The same test-only inherited model seam is used by flutter_map_maplibre's
// own widget tests to mount MapLibreMap children without the native renderer.
// ignore: implementation_imports
import 'package:maplibre_platform_interface/src/widget/inherited_model.dart'
    show MapLibreInheritedModel;
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:gps_bahar/models/track.dart';
import 'package:gps_bahar/models/waypoint.dart';
import 'package:gps_bahar/pages/map_page.dart';
import 'package:gps_bahar/utils/coordinate_formatter.dart';
import 'package:gps_bahar/widgets/map/map_perspective.dart';

/// A lightweight MapLibre platform for widget tests.
///
/// The production renderer uses native FFI and cannot run in Flutter's
/// headless widget-test environment. This fake follows the test harness used
/// by flutter_map_maplibre itself: it supplies the inherited map controller,
/// tracks the current camera and projects marker coordinates into the same
/// flat Web Mercator frame as the surrounding FlutterMap.
class _TestMapLibrePlatform extends mlpi.MapLibrePlatform
    with MockPlatformInterfaceMixin {
  _TestMapLibreMapState? lastState;

  @override
  mlpi.MapLibreMapState createWidgetState() =>
      lastState = _TestMapLibreMapState();
}

class _TestMapLibreMapState extends mlpi.MapLibreMapState {
  BoxConstraints _constraints = const BoxConstraints();

  @override
  mlpi.StyleController? get style => null;

  @override
  void initState() {
    super.initState();
    isInitialized = true;
    camera = widget.camera ??
        const mlpi.CameraPosition(
          center: mlpi.Geographic(lon: -15.9355, lat: 23.7136),
          zoom: 13,
          bearing: 0,
          pitch: 0,
        );
  }

  @override
  void didUpdateCallbacks() {}

  @override
  void applyCamera(mlpi.CameraPosition nextCamera) {
    camera = nextCamera;
  }

  @override
  mlpi.Geographic toLngLat(Offset screenLocation) =>
      const mlpi.Geographic(lon: -15.9355, lat: 23.7136);

  @override
  Offset toScreenLocation(mlpi.Geographic lngLat) =>
      toScreenLocations([lngLat]).single;

  @override
  List<Offset> toScreenLocations(List<mlpi.Geographic> lngLats) {
    final currentCamera = camera;
    if (currentCamera == null || !_constraints.hasBoundedWidth ||
        !_constraints.hasBoundedHeight) {
      return List<Offset>.filled(lngLats.length, Offset.zero);
    }

    // MapLibre uses 512px tiles; flutter_map uses 256px tiles. This public
    // adapter extension converts the same camera into flutter_map's frame.
    final mapCamera = currentCamera.toFlutterMapCamera(_constraints);
    return [
      for (final point in lngLats)
        mapCamera.latLngToScreenOffset(LatLng(point.lat, point.lon)),
    ];
  }

  @override
  Future<List<mlpi.RenderedFeature>> queryRenderedFeatures(
    mlpi.QueryGeometry geometry, {
    List<String>? layerIds,
    mlpi.Expression<bool>? filter,
  }) async => const [];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _constraints = constraints;
      return MapLibreInheritedModel(
        mapController: this,
        cameraPosition: camera,
        child: Stack(children: widget.children),
      );
    },
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _buildMapPage({
  required ValueListenable<int> liveUpdates,
  required MapPageLiveState Function() liveState,
  required ValueChanged<Waypoint> onWaypointTap,
  ValueChanged<Track>? onTrackTap,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: MapPage(
        onMapControllerChanged: (_) {},
        liveUpdates: liveUpdates,
        liveState: liveState,
        waypoints: const [
          Waypoint(
            id: 'saved-1',
            name: 'Saved waypoint',
            latitude: 23.71,
            longitude: -15.93,
          ),
        ],
        onToggleTrack: () {},
        onTrackColorChanged: (_) {},
        onTrackTap: onTrackTap ?? (_) {},
        onWaypointTap: onWaypointTap,
        valueForField: (field) => field == 'الاتجاه' ? '90°' : '—',
        coordinateFormat: CoordinateFormat.degreesDecimalMinutes,
        onMapLongPress: (_) {},
        onPage: () {},
        onMenu: () {},
        onGoto: () {},
        onMark: () {},
        onMyLocation: () {},
      ),
    ),
  );
}

void main() {
  setUp(() {
    mlpi.MapLibrePlatform.instance = _TestMapLibrePlatform();
  });

  testWidgets(
    'tapping a saved waypoint opens its details callback',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final liveUpdates = ValueNotifier<int>(0);
      addTearDown(liveUpdates.dispose);

      Waypoint? openedWaypoint;
      const live = MapPageLiveState(
        currentPos: null,
        destinationPos: null,
        heading: 0,
        satellitesInUse: 0,
        gpsAccuracyMeters: null,
        activeTrack: null,
        displayedTrack: null,
        isTracking: false,
        trackColorValue: 0xFFFF0000,
      );

      await tester.pumpWidget(
        _buildMapPage(
          liveUpdates: liveUpdates,
          liveState: () => live,
          onWaypointTap: (waypoint) => openedWaypoint = waypoint,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('savedWaypointMarker-saved-1')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('savedWaypointMarker-saved-1')));
      await tester.pump();

      expect(openedWaypoint?.id, 'saved-1');
    },
  );

  testWidgets(
    'MapLibre-rendered tracks keep the track selection callback',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final liveUpdates = ValueNotifier<int>(0);
      addTearDown(liveUpdates.dispose);

      final start = DateTime.utc(2027, 1, 1, 12);
      final track = Track(
        id: 'displayed-1',
        name: 'Displayed route',
        startedAt: start,
        endedAt: start.add(const Duration(minutes: 1)),
        colorValue: 0xFF197BBF,
        points: [
          TrackPoint(
            latitude: 23.7136,
            longitude: -15.9555,
            recordedAt: start,
          ),
          TrackPoint(
            latitude: 23.7136,
            longitude: -15.9155,
            recordedAt: start.add(const Duration(minutes: 1)),
          ),
        ],
      );

      Track? openedTrack;
      final live = MapPageLiveState(
        currentPos: null,
        destinationPos: null,
        heading: 0,
        satellitesInUse: 0,
        gpsAccuracyMeters: null,
        activeTrack: null,
        displayedTrack: track,
        isTracking: false,
        trackColorValue: track.colorValue,
      );

      await tester.pumpWidget(
        _buildMapPage(
          liveUpdates: liveUpdates,
          liveState: () => live,
          onWaypointTap: (_) {},
          onTrackTap: (value) => openedTrack = value,
        ),
      );
      await tester.pumpAndSettle();

      // Native MapLibre reports the tapped coordinate; GPS Bahar keeps the
      // existing track hit-test and details callback.
      final map = tester.widget<ml.MapLibreMap>(
        find.byType(ml.MapLibreMap),
      );
      expect(map.onClick, isNotNull);
      map.onClick!(
        const ml.MapEventClick(
          point: ml.Geographic(lon: -15.9355, lat: 23.7136),
          screenPoint: Offset.zero,
        ),
      );
      await tester.pump();

      expect(openedTrack?.id, track.id);
    },
  );

  testWidgets(
    'live GPS updates refresh only live layers and keep base map and saved markers stable',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final liveUpdates = ValueNotifier<int>(0);
      addTearDown(liveUpdates.dispose);

      var live = const MapPageLiveState(
        currentPos: LatLng(23.70, -15.90),
        destinationPos: null,
        heading: 45,
        satellitesInUse: 8,
        gpsAccuracyMeters: 6,
        activeTrack: null,
        displayedTrack: null,
        isTracking: false,
        trackColorValue: 0xFFFF0000,
      );

      await tester.pumpWidget(
        _buildMapPage(
          liveUpdates: liveUpdates,
          liveState: () => live,
          onWaypointTap: (_) {},
        ),
      );
      await tester.pumpAndSettle();

      final mapFinder = find.byType(ml.MapLibreMap);
      final perspectiveFinder = find.byType(MapPerspectiveSurface);
      // MapLibreMap is now the root renderer and also owns the camera.
      final tileFinder = mapFinder;
      final savedMarkersFinder =
          find.byKey(const ValueKey('savedWaypointMarkerLayer'));
      final liveMarkersFinder =
          find.byKey(const ValueKey('liveVesselMarkerLayer'));
      // FlutterMapAdapter exposes each keyed MapLibre WidgetLayer; the
      // original FlutterMap MarkerLayer is its descendant.
      final savedMarkerLayerFinder = find.descendant(
        of: savedMarkersFinder,
        matching: find.byType(MarkerLayer),
      );
      final liveMarkerLayerFinder = find.descendant(
        of: liveMarkersFinder,
        matching: find.byType(MarkerLayer),
      );

      expect(mapFinder, findsOneWidget);
      expect(
        tester.widget<ml.MapLibreMap>(mapFinder).options.movements.rotate,
        isFalse,
      );
      expect(perspectiveFinder, findsOneWidget);
      expect(find.byType(ml.MapLibreMap), findsOneWidget);
      expect(find.byType(ml.SourceAttribution), findsOneWidget);
      expect(tileFinder, findsOneWidget);
      expect(savedMarkersFinder, findsOneWidget);
      expect(liveMarkersFinder, findsOneWidget);
      expect(savedMarkerLayerFinder, findsOneWidget);
      expect(liveMarkerLayerFinder, findsOneWidget);

      final mapBefore = tester.widget<ml.MapLibreMap>(mapFinder);
      final perspectiveBefore =
          tester.widget<MapPerspectiveSurface>(perspectiveFinder);
      final mapLibreLayerBefore = tester.widget<ml.MapLibreMap>(tileFinder);
      final savedMarkersBefore =
          tester.widget<MarkerLayer>(savedMarkerLayerFinder);
      expect(savedMarkersBefore.markers, hasLength(1));
      expect(
        savedMarkersBefore.markers.single.point,
        const ml.Geographic(lon: -15.93, lat: 23.71),
      );

      const nextPosition = LatLng(23.705, -15.905);
      live = const MapPageLiveState(
        currentPos: nextPosition,
        destinationPos: null,
        heading: 92,
        satellitesInUse: 10,
        gpsAccuracyMeters: 4,
        activeTrack: null,
        displayedTrack: null,
        isTracking: false,
        trackColorValue: 0xFFFF0000,
      );
      liveUpdates.value++;
      await tester.pump();

      final liveMarkersAfter =
          tester.widget<MarkerLayer>(liveMarkerLayerFinder);
      expect(liveMarkersAfter.markers, hasLength(1));
      expect(
        liveMarkersAfter.markers.single.point,
        const ml.Geographic(lon: -15.905, lat: 23.705),
      );

      expect(identical(mapBefore, tester.widget<ml.MapLibreMap>(mapFinder)), isTrue);
      expect(
        identical(
          perspectiveBefore,
          tester.widget<MapPerspectiveSurface>(perspectiveFinder),
        ),
        isTrue,
      );
      expect(find.byType(ml.MapLibreMap), findsOneWidget);
      expect(
        identical(
          mapLibreLayerBefore,
          tester.widget<ml.MapLibreMap>(tileFinder),
        ),
        isTrue,
      );
      expect(
        identical(
          savedMarkersBefore,
          tester.widget<MarkerLayer>(savedMarkerLayerFinder),
        ),
        isTrue,
      );
    },
  );
}
