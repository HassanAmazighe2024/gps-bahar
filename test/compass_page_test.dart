import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/pages/compass_page.dart';

void main() {
  testWidgets('shows the selected GOTO name in the target field',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CompassPage(
            heading: 0,
            targetBearing: 45,
            currentLatitude: 23.7,
            currentLongitude: -15.9,
            gpsStatus: 'GPS متصل',
            fields: const ['السرعة', 'المسافة', 'الهدف', 'وقت الوصول'],
            valueForField: (field) =>
                field == 'الهدف' ? 'ميناء الداخلة' : '—',
            onFieldChanged: (_, __) {},
            onGpsStatusTap: () {},
            onPage: () {},
            onMenu: () {},
            onGoto: () {},
            onMark: () {},
          ),
        ),
      ),
    );

    expect(find.text('الهدف'), findsOneWidget);
    expect(find.text('ميناء الداخلة'), findsOneWidget);
  });
}
