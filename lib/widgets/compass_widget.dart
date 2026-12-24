import 'dart:math' as math;

import 'package:flutter/material.dart';

class CompassWidget extends StatelessWidget {
  const CompassWidget({super.key, required this.heading});

  final double heading;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, compassConstraints) {
        final side = math
            .min(
              compassConstraints.maxWidth,
              compassConstraints.maxHeight,
            )
            .toDouble();
        return SizedBox(
          width: side,
          height: side,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: CompassPainter(heading: heading),
            ),
          ),
        );
      },
    );
  }
}

class CompassPainter extends CustomPainter {
  const CompassPainter({required this.heading});

  final double heading;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 50 || size.height < 50) return;

    final safeHeading =
        heading.isFinite && heading >= 0 ? heading % 360 : 0.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.max(
      10.0,
      math.min(size.width, size.height) / 2 - 15,
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFFE8EDE6),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.grey
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-safeHeading * math.pi / 180);

    final tickPaint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 1.5;
    for (int i = 0; i < 360; i += 10) {
      final angle = i * math.pi / 180;
      final outer = radius - 2;
      final inner = radius - (i % 30 == 0 ? 14 : 9);
      canvas.drawLine(
        Offset(math.sin(angle) * inner, -math.cos(angle) * inner),
        Offset(math.sin(angle) * outer, -math.cos(angle) * outer),
        tickPaint,
      );
    }

    _drawLabel(canvas, 'N', const Offset(0, -1), radius - 28,
        color: Colors.red, fontSize: 22);
    _drawLabel(canvas, 'E', const Offset(1, 0), radius - 28,
        color: Colors.black, fontSize: 22);
    _drawLabel(canvas, 'S', const Offset(0, 1), radius - 28,
        color: Colors.black, fontSize: 22);
    _drawLabel(canvas, 'W', const Offset(-1, 0), radius - 28,
        color: Colors.black, fontSize: 22);

    for (final degree in [45, 135, 225, 315]) {
      final angle = degree * math.pi / 180;
      final position = Offset(
        math.sin(angle) * (radius - 35),
        -math.cos(angle) * (radius - 35),
      );
      _drawText(canvas, '$degree', position, 22, Colors.black);
    }

    canvas.restore();

    canvas.save();
    canvas.translate(center.dx, center.dy);
    final triangle = Path()
      ..moveTo(0, -radius + 48)
      ..lineTo(30, 20)
      ..quadraticBezierTo(30, 28, 22, 28)
      ..lineTo(-22, 28)
      ..quadraticBezierTo(-30, 28, -30, 20)
      ..close();
    canvas.drawPath(
      triangle,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  void _drawLabel(
    Canvas canvas,
    String label,
    Offset direction,
    double distance, {
    required Color color,
    required double fontSize,
  }) {
    _drawText(canvas, label, direction * distance, fontSize, color);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset position,
    double fontSize,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      position - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CompassPainter oldDelegate) {
    return oldDelegate.heading != heading;
  }
}
