import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/widgets/gps_bar.dart';

void main() {
  testWidgets('shows the shared GPS header and four signal columns',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GpsBar(satellitesInUse: 6, accuracyMeters: 15),
        ),
      ),
    );

    expect(find.text('GPS BAHAR'), findsOneWidget);
    expect(find.byIcon(Icons.person), findsOneWidget);
    expect(find.byType(SignalBars), findsOneWidget);
    expect(find.byType(AccuracyRings), findsOneWidget);
    expect(tester.getSize(find.byType(GpsBar)).height, 56);

    for (var index = 0; index < 4; index++) {
      expect(find.byKey(ValueKey('gpsSignalBar$index')), findsOneWidget);
    }

    Color? barColor(int index) {
      final bar = tester.widget<Container>(
        find.byKey(ValueKey('gpsSignalBar$index')),
      );
      return (bar.decoration! as BoxDecoration).color;
    }

    expect(barColor(0), Colors.white);
    expect(barColor(1), Colors.white);
    expect(barColor(2), Colors.white);
    expect(barColor(3), Colors.white.withValues(alpha: 0.30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not illuminate satellite columns without real data',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GpsBar(satellitesInUse: null, accuracyMeters: null),
        ),
      ),
    );

    for (var index = 0; index < 4; index++) {
      final bar = tester.widget<Container>(
        find.byKey(ValueKey('gpsSignalBar$index')),
      );
      expect(
        (bar.decoration! as BoxDecoration).color,
        Colors.white.withValues(alpha: 0.30),
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('accuracy indicator handles available and missing readings',
      (tester) async {
    for (final accuracy in <double?>[5, 15, 40, null]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GpsBar(
              satellitesInUse: 9,
              accuracyMeters: accuracy,
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('gpsAccuracyRings')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('opens the optional account action when the avatar is tapped',
      (tester) async {
    var tapCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GpsBar(
            satellitesInUse: null,
            accuracyMeters: null,
            onUserTap: () => tapCount++,
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.person));
    expect(tapCount, 1);
  });

  testWidgets('keeps the GPS header in left-to-right order in Arabic',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: GpsBar(satellitesInUse: 9, accuracyMeters: 5),
          ),
        ),
      ),
    );

    final brandX = tester.getCenter(find.text('GPS BAHAR')).dx;
    final signalX = tester.getCenter(find.byKey(const ValueKey('gpsSignalBar0'))).dx;
    final accuracyX = tester.getCenter(find.byKey(const ValueKey('gpsAccuracyRings'))).dx;
    final profileX = tester.getCenter(find.byIcon(Icons.person)).dx;

    expect(brandX, lessThan(signalX));
    expect(signalX, lessThan(accuracyX));
    expect(accuracyX, lessThan(profileX));
  });

}
