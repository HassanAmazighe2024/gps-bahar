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
  static const double perspectiveDepth = 0.0012;
  static const double _tiltRadians = tiltDegrees * math.pi / 180;
  static final double verticalFillScale = 1 / math.cos(_tiltRadians);

  static Matrix4 _transformForHeight(double height) {
    final halfHeight = height / 2;
    final depthAtEdge =
        perspectiveDepth * halfHeight * math.sin(_tiltRadians);
    final denominator = 1 - depthAtEdge * depthAtEdge;
    final verticalOffset = denominator > 0
        ? -(halfHeight * depthAtEdge / denominator)
        : 0.0;

    return Matrix4.identity()
      ..translate(0.0, verticalOffset)
      ..setEntry(3, 2, perspectiveDepth)
      ..scale(1.0, verticalFillScale, 1.0)
      ..rotateX(-_tiltRadians);
  }

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 0.0;
        return Transform(
          alignment: Alignment.center,
          transform: _transformForHeight(height),
          transformHitTests: true,
          child: child,
        );
      },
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
