import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/app_settings.dart';
import 'package:gps_bahar/pages/compass_page.dart';

Widget _buildCompass({
  required String targetName,
  double heading = 0,
  double? targetBearing = 45,
  List<String>? fields,
  String destinationBearingValue = '123°',
  CompassStyle compassStyle = CompassStyle.numbers,
  ValueChanged<CompassStyle>? onCompassStyleChanged,
  void Function(int index, String value)? onFieldChanged,
  VoidCallback? onGpsStatusTap,
}) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
      body: CompassPage(
        heading: heading,
        targetBearing: targetBearing,
        currentLatitude: 23.7,
        currentLongitude: -15.9,
        gpsStatus: 'GPS متصل',
        targetName: targetName,
        fields: fields ?? const ['السرعة', 'المسافة', 'الموقع', 'وقت الوصول'],
        valueForField: (field) => field == 'الموقع'
            ? '23.7, -15.9'
            : field == 'الوجهة'
                ? destinationBearingValue
                : '—',
        onFieldChanged: onFieldChanged ?? (_, __) {},
        compassStyle: compassStyle,
        onCompassStyleChanged: onCompassStyleChanged ?? (_) {},
        onGpsStatusTap: onGpsStatusTap ?? () {},
        onPage: () {},
        onMenu: () {},
        onGoto: () {},
        onMark: () {},
      ),
      ),
    ),
  );
}

Finder _targetNameInOval(String name) => find.descendant(
      of: find.byType(InkWell),
      matching: find.text(name),
    );

void main() {

  testWidgets('keeps action buttons in left-to-right order in Arabic layout',
      (tester) async {
    await tester.pumpWidget(_buildCompass(targetName: 'ميناء الداخلة'));

    final actionRow = find.byKey(const ValueKey('compassActionButtonsRow'));
    expect(actionRow, findsOneWidget);
    expect(Directionality.of(tester.element(actionRow)), TextDirection.ltr);

    final leftToRightCenters = ['PAGE', 'MENU', 'GOTO', 'MARK']
        .map((label) => tester.getCenter(find.text(label)).dx)
        .toList();
    expect(leftToRightCenters, orderedEquals([...leftToRightCenters]..sort()));
    expect(tester.widget<Text>(find.text('السرعة')).textDirection,
        TextDirection.rtl);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is CompassPainter,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is CompassPainter,
      ),
      findsOneWidget,
    );
  });
  testWidgets('destination field displays bearing with a directional icon',
      (tester) async {
    await tester.pumpWidget(
      _buildCompass(
        targetName: 'ميناء الداخلة',
        targetBearing: 90,
        fields: const ['الوجهة', 'المسافة', 'الموقع', 'وقت الوصول'],
        destinationBearingValue: '90°',
      ),
    );

    expect(find.text('الوجهة'), findsOneWidget);
    expect(find.text('90°'), findsOneWidget);
    expect(find.byIcon(Icons.navigation), findsOneWidget);
  });

  testWidgets('field selector offers target bearing instead of depth',
      (tester) async {
    // Match a typical portrait phone viewport so the original, non-scrollable
    // eight-option picker is tested at its intended on-device size.
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_buildCompass(targetName: 'ميناء الداخلة'));
    await tester.longPress(find.text('السرعة'));
    await tester.pumpAndSettle();

    expect(find.text('الوجهة'), findsOneWidget);
    expect(find.text('العمق'), findsNothing);
    expect(find.byIcon(Icons.navigation), findsOneWidget);
  });

  testWidgets('compass quickly catches up to the latest GPS COG', (tester) async {
    await tester.pumpWidget(
      _buildCompass(targetName: 'ميناء الداخلة', heading: 45),
    );
    await tester.pumpWidget(
      _buildCompass(targetName: 'ميناء الداخلة', heading: 82),
    );

    for (var frame = 0; frame < 25; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    final compass = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is CompassPainter,
      ),
    );
    final painter = compass.painter! as CompassPainter;
    expect((painter.heading - 82).abs(), lessThan(1));
  });

  testWidgets('dial animation does not rebuild the compass action row',
      (tester) async {
    await tester.pumpWidget(
      _buildCompass(targetName: 'ميناء الداخلة', heading: 45),
    );
    await tester.pumpWidget(
      _buildCompass(targetName: 'ميناء الداخلة', heading: 82),
    );

    final rowFinder = find.byKey(const ValueKey('compassActionButtonsRow'));
    final rowBeforeAnimation = tester.widget<Row>(rowFinder);
    await tester.pump(const Duration(milliseconds: 16));
    final rowAfterAnimation = tester.widget<Row>(rowFinder);

    expect(identical(rowBeforeAnimation, rowAfterAnimation), isTrue);
  });

  testWidgets('compass style picker reports the newly selected style',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var selectedStyle = CompassStyle.numbers;
    await tester.pumpWidget(
      _buildCompass(
        targetName: 'ميناء الداخلة',
        onCompassStyleChanged: (style) => selectedStyle = style,
      ),
    );

    await tester.longPress(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is CompassPainter,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('بحري'), findsOneWidget);
    await tester.tap(find.text('بحري'));
    await tester.pumpAndSettle();

    expect(selectedStyle, CompassStyle.marine);
  });

  testWidgets('field chooser reports a change for only the selected box',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    int? changedIndex;
    String? changedField;
    await tester.pumpWidget(
      _buildCompass(
        targetName: 'ميناء الداخلة',
        onFieldChanged: (index, field) {
          changedIndex = index;
          changedField = field;
        },
      ),
    );

    await tester.longPress(find.text('السرعة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الوجهة'));
    await tester.pumpAndSettle();

    expect(changedIndex, 0);
    expect(changedField, 'الوجهة');
  });

  testWidgets('shows the selected waypoint name alone in the oval',
      (tester) async {
    await tester.pumpWidget(_buildCompass(targetName: 'ميناء الداخلة'));

    expect(_targetNameInOval('ميناء الداخلة'), findsOneWidget);
    expect(find.text('الهدف'), findsNothing);
    expect(find.text('الموقع'), findsOneWidget);
    expect(find.text('GPS: GPS متصل'), findsNothing);
    expect(find.text('GPS: 23.7000, -15.9000'), findsNothing);
  });

  testWidgets('shows a numeric waypoint name unchanged in the oval',
      (tester) async {
    await tester.pumpWidget(_buildCompass(targetName: '70'));

    expect(_targetNameInOval('70'), findsOneWidget);
  });

  testWidgets('shows a placeholder when no GOTO destination is selected',
      (tester) async {
    await tester.pumpWidget(_buildCompass(targetName: '—'));

    expect(_targetNameInOval('—'), findsOneWidget);
  });

  testWidgets('keeps the oval tap callback working', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _buildCompass(
        targetName: 'ميناء الداخلة',
        onGpsStatusTap: () => tapped = true,
      ),
    );

    await tester.tap(find.byType(InkWell));
    expect(tapped, isTrue);
  });
}
