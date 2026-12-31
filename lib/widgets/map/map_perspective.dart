import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Adds a fixed perspective to the one real, georeferenced map surface.
///
/// The map camera and tile provider remain untouched. Transform hit testing is
/// enabled so taps and long-presses still resolve to their real map coordinates.
class MapPerspectiveSurface extends StatelessWidget {
  const MapPerspectiveSurface({
    super.key,
    required this.child,
  });

  static const double tiltDegrees = 35;
  static const double verticalFillScale = 1.22;
  static const double perspectiveDepth = 0.0012;
  static const double _tiltRadians = tiltDegrees * math.pi / 180;

  static final Matrix4 _surfaceTransform = Matrix4.identity()
    ..setEntry(3, 2, perspectiveDepth)
    ..scale(1.0, verticalFillScale, 1.0)
    ..rotateX(-_tiltRadians);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform(
      alignment: Alignment.center,
      transform: _surfaceTransform,
      transformHitTests: true,
      child: child,
    );
  }
}

/// Keeps point, vessel, destination, and track icons upright on the tilted map.
class MapPerspectiveMarker extends StatelessWidget {
  const MapPerspectiveMarker({
    super.key,
    required this.child,
  });

  static final Matrix4 _counterTransform = Matrix4.identity()
    ..rotateX(MapPerspectiveSurface._tiltRadians)
    ..scale(1.0, 1.0 / MapPerspectiveSurface.verticalFillScale, 1.0);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform(
      alignment: Alignment.center,
      transform: _counterTransform,
      transformHitTests: true,
      child: child,
    );
  }
}
