import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gps_bahar/widgets/map/map_perspective.dart';

void main() {
  testWidgets('map surface overscans its clipped viewport and keeps hit tests',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 180,
            height: 240,
            child: MapPerspectiveSurface(
              child: SizedBox.expand(
                key: ValueKey('geographic-map-surface'),
              ),
            ),
          ),
        ),
      ),
    );

    final surface = tester.widget<Transform>(find.byType(Transform).first);
    expect(surface.alignment, Alignment.center);
    expect(surface.transformHitTests, isTrue);
    final expectedPerspectiveDepth =
        MapPerspectiveSurface.perspectiveDepth *
        math.cos(MapPerspectiveSurface.tiltDegrees * math.pi / 180);
    expect(
      surface.transform.entry(3, 2),
      closeTo(expectedPerspectiveDepth, 0.000001),
    );
    expect(
      surface.transform.entry(1, 2).abs(),
      greaterThan(0.1),
    );

    expect(
      tester.getSize(find.byType(MapPerspectiveSurface)),
      const Size(180, 240),
    );
    final expandedMap =
        tester.getSize(find.byKey(const ValueKey('geographic-map-surface')));
    expect(expandedMap.width, greaterThan(180));
    expect(expandedMap.height, greaterThan(240));
  });

  testWidgets('map overscan adapts to compact, tall, tablet, and landscape viewports',
      (tester) async {
    const viewportSizes = <Size>[
      Size(160, 220), // compact phone
      Size(360, 720), // tall phone
      Size(800, 600), // tablet-like landscape viewport
      Size(640, 300), // short landscape viewport
    ];

    for (final viewportSize in viewportSizes) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.fromSize(
              size: viewportSize,
              child: const MapPerspectiveSurface(
                child: SizedBox.expand(
                  key: ValueKey('responsive-geographic-map-surface'),
                ),
              ),
            ),
          ),
        ),
      );

      final frameSize = tester.getSize(find.byType(MapPerspectiveSurface));
      final mapSize = tester.getSize(
        find.byKey(const ValueKey('responsive-geographic-map-surface')),
      );
      final edgeDepth = MapPerspectiveSurface.perspectiveDepth *
          (viewportSize.height / 2) *
          math.sin(MapPerspectiveSurface.tiltDegrees * math.pi / 180);
      final expectedScale = 1 / (1 - edgeDepth);

      expect(frameSize, viewportSize);
      expect(mapSize.width, closeTo(viewportSize.width * expectedScale, 0.01));
      expect(mapSize.height, closeTo(viewportSize.height * expectedScale, 0.01));
      expect(mapSize.width, greaterThan(viewportSize.width));
      expect(mapSize.height, greaterThan(viewportSize.height));
    }
  });

  testWidgets('marker compensation cancels map tilt but retains perspective',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MapPerspectiveSurface(
          child: MapPerspectiveMarker(
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      ),
    );

    final transforms =
        tester.widgetList<Transform>(find.byType(Transform)).toList();
    expect(transforms, hasLength(2));

    final combined = transforms.first.transform.clone()
      ..multiply(transforms.last.transform);

    expect(combined.entry(1, 1), closeTo(1, 0.00001));
    expect(combined.entry(2, 2), closeTo(1, 0.00001));
    expect(combined.entry(1, 2), closeTo(0, 0.00001));
    expect(combined.entry(2, 1), closeTo(0, 0.00001));
    expect(
      combined.entry(3, 2),
      closeTo(MapPerspectiveSurface.perspectiveDepth, 0.000001),
    );
  });
}
