import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/waypoint.dart';
import 'package:gps_bahar/pages/locations_page.dart';
import 'package:gps_bahar/utils/distance_formatter.dart';
import 'package:latlong2/latlong.dart';

Waypoint _waypoint({
  required String id,
  required String name,
  required double latitude,
  required double longitude,
  DateTime? createdAt,
}) {
  return Waypoint(
    id: id,
    name: name,
    latitude: latitude,
    longitude: longitude,
    createdAt: createdAt,
  );
}

Widget _buildPage({
  required List<Waypoint> waypoints,
  required ValueNotifier<LatLng?> position,
}) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: LocationsPage(
      waypoints: waypoints,
      selectedWaypointId: null,
      currentPosition: position,
      distanceUnit: DistanceUnit.nautical,
      onSelect: (_) async {},
      onDelete: (_) async {},
      onChangeMark: (_) async => null,
    ),
  );
}

void main() {
  testWidgets('shows saved waypoint names and live distance/bearing',
      (tester) async {
    final position = ValueNotifier<LatLng?>(const LatLng(0, 0));
    addTearDown(position.dispose);
    await tester.pumpWidget(
      _buildPage(
        waypoints: [
          _waypoint(
            id: 'east',
            name: 'مكان الصيد',
            latitude: 0,
            longitude: 1,
          ),
        ],
        position: position,
      ),
    );

    expect(find.text('مكان الصيد'), findsOneWidget);
    expect(find.textContaining('NM'), findsOneWidget);
    expect(find.textContaining('90°'), findsOneWidget);
    expect(find.text('نقطة 001'), findsNothing);
  });


  testWidgets('keeps waypoint controls LTR while the Arabic name stays RTL',
      (tester) async {
    final position = ValueNotifier<LatLng?>(const LatLng(0, 0));
    addTearDown(position.dispose);
    await tester.pumpWidget(
      _buildPage(
        waypoints: [
          _waypoint(
            id: 'east',
            name: 'مكان الصيد',
            latitude: 0,
            longitude: 1,
          ),
        ],
        position: position,
      ),
    );

    final row = find.byKey(const ValueKey('waypointControlsRow-east'));
    expect(row, findsOneWidget);
    expect(Directionality.of(tester.element(row)), TextDirection.ltr);
    expect(tester.widget<Text>(find.text('مكان الصيد')).textDirection,
        TextDirection.rtl);
    expect(tester.widget<Text>(find.text('GOTO')).textDirection,
        TextDirection.ltr);
  });
  testWidgets('sorts saved locations by nearest GPS distance', (tester) async {
    final position = ValueNotifier<LatLng?>(const LatLng(0, 0));
    addTearDown(position.dispose);
    await tester.pumpWidget(
      _buildPage(
        waypoints: [
          _waypoint(
            id: 'far',
            name: 'الموقع البعيد',
            latitude: 1,
            longitude: 0,
          ),
          _waypoint(
            id: 'near',
            name: 'الموقع القريب',
            latitude: 0,
            longitude: 0.01,
          ),
        ],
        position: position,
      ),
    );

    final nearTop = tester.getTopLeft(find.text('الموقع القريب')).dy;
    final farTop = tester.getTopLeft(find.text('الموقع البعيد')).dy;
    expect(nearTop, lessThan(farTop));
  });

  testWidgets('search filters saved locations by name', (tester) async {
    final position = ValueNotifier<LatLng?>(const LatLng(0, 0));
    addTearDown(position.dispose);
    await tester.pumpWidget(
      _buildPage(
        waypoints: [
          _waypoint(
            id: 'port',
            name: 'الميناء',
            latitude: 0,
            longitude: 1,
          ),
          _waypoint(
            id: 'fishing',
            name: 'مكان الصيد',
            latitude: 0,
            longitude: 2,
          ),
        ],
        position: position,
      ),
    );

    await tester.tap(find.text('بحث'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'الميناء');
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('port')),
        matching: find.text('الميناء'),
      ),
      findsOneWidget,
    );
    expect(find.text('مكان الصيد'), findsNothing);
  });

  testWidgets('shows unavailable values until GPS position is available',
      (tester) async {
    final position = ValueNotifier<LatLng?>(null);
    addTearDown(position.dispose);
    await tester.pumpWidget(
      _buildPage(
        waypoints: [
          _waypoint(
            id: 'harbour',
            name: 'الميناء',
            latitude: 23.7,
            longitude: -15.9,
          ),
        ],
        position: position,
      ),
    );

    expect(find.textContaining('—  •  —'), findsOneWidget);

    position.value = const LatLng(23.7, -15.9);
    await tester.pump();

    expect(find.text('0 m  •  0°'), findsOneWidget);
  });
}
