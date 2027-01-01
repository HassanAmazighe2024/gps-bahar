import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:gps_bahar/models/waypoint.dart';
import 'package:gps_bahar/pages/map_page.dart';
import 'package:gps_bahar/utils/coordinate_formatter.dart';
import 'package:gps_bahar/widgets/map/map_perspective.dart';

Widget _buildMapPage({
  required MapController mapController,
  required ValueListenable<int> liveUpdates,
  required MapPageLiveState Function() liveState,
  required ValueChanged<Waypoint> onWaypointTap,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: MapPage(
        mapController: mapController,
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
        onTrackTap: (_) {},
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
  testWidgets(
    'tapping a saved waypoint opens its details callback',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mapController = MapController();
      final liveUpdates = ValueNotifier<int>(0);
      addTearDown(mapController.dispose);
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
          mapController: mapController,
          liveUpdates: liveUpdates,
          liveState: () => live,
          onWaypointTap: (waypoint) => openedWaypoint = waypoint,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('savedWaypointMarker-saved-1')));
      await tester.pump();

      expect(openedWaypoint?.id, 'saved-1');
    },
  );

  testWidgets(
    'live GPS updates refresh only live layers and keep base map and saved markers stable',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mapController = MapController();
      final liveUpdates = ValueNotifier<int>(0);
      addTearDown(mapController.dispose);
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
          mapController: mapController,
          liveUpdates: liveUpdates,
          liveState: () => live,
          onWaypointTap: (_) {},
        ),
      );
      await tester.pumpAndSettle();

      final mapFinder = find.byType(FlutterMap);
      final perspectiveFinder = find.byType(MapPerspectiveSurface);
      final tileFinder = find.byKey(const ValueKey('baseMapTileLayer'));
      final savedMarkersFinder =
          find.byKey(const ValueKey('savedWaypointMarkerLayer'));
      final liveMarkersFinder =
          find.byKey(const ValueKey('liveVesselMarkerLayer'));

      expect(mapFinder, findsOneWidget);
      expect(perspectiveFinder, findsOneWidget);
      expect(find.byType(MapLibreLayer), findsOneWidget);
      expect(find.byType(ml.SourceAttribution), findsOneWidget);
      expect(tileFinder, findsOneWidget);
      expect(savedMarkersFinder, findsOneWidget);
      expect(liveMarkersFinder, findsOneWidget);

      final mapBefore = tester.widget<FlutterMap>(mapFinder);
      final perspectiveBefore =
          tester.widget<MapPerspectiveSurface>(perspectiveFinder);
      final mapLibreLayerBefore = tester.widget<MapLibreLayer>(tileFinder);
      final savedMarkersBefore =
          tester.widget<MarkerLayer>(savedMarkersFinder);
      expect(savedMarkersBefore.markers, hasLength(1));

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
          tester.widget<MarkerLayer>(liveMarkersFinder);
      expect(liveMarkersAfter.markers, hasLength(1));
      expect(liveMarkersAfter.markers.single.point, nextPosition);

      expect(identical(mapBefore, tester.widget<FlutterMap>(mapFinder)), isTrue);
      expect(
        identical(
          perspectiveBefore,
          tester.widget<MapPerspectiveSurface>(perspectiveFinder),
        ),
        isTrue,
      );
      expect(find.byType(MapLibreLayer), findsOneWidget);
      expect(
        identical(
          mapLibreLayerBefore,
          tester.widget<MapLibreLayer>(tileFinder),
        ),
        isTrue,
      );
      expect(
        identical(
          savedMarkersBefore,
          tester.widget<MarkerLayer>(savedMarkersFinder),
        ),
        isTrue,
      );
    },
  );
}
