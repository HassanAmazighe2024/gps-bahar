import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Adds a fixed perspective to the one real, georeferenced map surface.
///
/// The map is rendered slightly larger than its clipped viewport so the
/// perspective projection cannot expose the white background at its edges.
/// The camera, tile provider, and geographic hit testing remain unchanged.
class MapPerspectiveSurface extends StatelessWidget {
  const MapPerspectiveSurface({
    super.key,
    required this.child,
  });

  static const double tiltDegrees = 35;
  static const double perspectiveDepth = 0.0012;
  static const double _tiltRadians = tiltDegrees * math.pi / 180;
  static final double verticalFillScale = 1 / math.cos(_tiltRadians);

  static double _overscanScaleForHeight(double height) {
    final depthAtViewportEdge =
        perspectiveDepth * (height / 2) * math.sin(_tiltRadians);
    final denominator = 1 - depthAtViewportEdge;
    return denominator > 0 ? 1 / denominator : 1;
  }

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
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
        final height =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 0.0;

        if (width <= 0 || height <= 0) return child;

        final overscanScale = _overscanScaleForHeight(height);
        final expandedWidth = width * overscanScale;
        final expandedHeight = height * overscanScale;

        return OverflowBox(
          alignment: Alignment.center,
          minWidth: expandedWidth,
          maxWidth: expandedWidth,
          minHeight: expandedHeight,
          maxHeight: expandedHeight,
          child: SizedBox(
            width: expandedWidth,
            height: expandedHeight,
            child: Transform(
              alignment: Alignment.center,
              transform: _transformForHeight(expandedHeight),
              transformHitTests: true,
              child: child,
            ),
          ),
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
    this.rotation = 0,
  });

  static final Matrix4 _counterTransform = Matrix4.identity()
    ..rotateX(MapPerspectiveSurface._tiltRadians)
    ..scale(1.0, 1.0 / MapPerspectiveSurface.verticalFillScale, 1.0);

  final Widget child;
  final double rotation;

  @override
  Widget build(BuildContext context) {
    // Apply counter-tilt first, then rotate the marker in screen space.
    // Keeping both operations in one matrix avoids nested-transform pivot
    // offsets that can make the vessel appear bent at some headings.
    final transform = Matrix4.rotationZ(rotation)
      ..multiply(_counterTransform);
    return Transform(
      alignment: Alignment.center,
      transform: transform,
      transformHitTests: true,
      child: child,
    );
  }
}
