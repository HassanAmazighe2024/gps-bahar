import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/mark_type.dart';

/// Draws one of the marine marker symbols supplied in the MARK picker.
class MarkIcon extends StatelessWidget {
  const MarkIcon(
    this.type, {
    super.key,
    this.size = 34,
  });

  final MarkType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MarkPainter(type),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.type);

  final MarkType type;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final unit = math.min(size.width, size.height) / 40;

    Paint stroke(Color color, [double width = 3]) => Paint()
      ..color = color
      ..strokeWidth = width * unit
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    Paint fill(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    void fish(double x, double y, double scale, Color color) {
      final path = Path()
        ..moveTo((x - 9 * scale) * unit, y * unit)
        ..quadraticBezierTo(
          x * unit,
          (y - 6 * scale) * unit,
          (x + 7 * scale) * unit,
          y * unit,
        )
        ..quadraticBezierTo(
          x * unit,
          (y + 6 * scale) * unit,
          (x - 9 * scale) * unit,
          y * unit,
        )
        ..moveTo((x + 7 * scale) * unit, y * unit)
        ..lineTo((x + 12 * scale) * unit, (y - 5 * scale) * unit)
        ..lineTo((x + 12 * scale) * unit, (y + 5 * scale) * unit)
        ..close();

      canvas.drawPath(path, fill(color));
      canvas.drawCircle(
        Offset((x - 5 * scale) * unit, (y - 1) * unit),
        1.4 * unit,
        fill(Colors.white),
      );
    }

    void flag(Color color) {
      canvas.drawLine(
        Offset(12 * unit, 5 * unit),
        Offset(12 * unit, 36 * unit),
        stroke(const Color(0xFF2F3A44), 3.4),
      );
      canvas.drawPath(
        Path()
          ..moveTo(12 * unit, 6 * unit)
          ..lineTo(33 * unit, 12 * unit)
          ..lineTo(12 * unit, 19 * unit)
          ..close(),
        fill(color),
      );
    }

    void buoy(Color color) {
      canvas.drawPath(
        Path()
          ..moveTo(14 * unit, 34 * unit)
          ..lineTo(17 * unit, 14 * unit)
          ..lineTo(23 * unit, 14 * unit)
          ..lineTo(26 * unit, 34 * unit)
          ..close(),
        fill(color),
      );
      canvas.drawRect(
        Rect.fromLTWH(15.6 * unit, 22 * unit, 8.8 * unit, 5 * unit),
        fill(Colors.white),
      );
      canvas.drawCircle(
        Offset(20 * unit, 9 * unit),
        4 * unit,
        fill(const Color(0xFFF28C28)),
      );
    }

    void triangle(Color background, Color foreground) {
      canvas.drawPath(
        Path()
          ..moveTo(20 * unit, 5 * unit)
          ..lineTo(37 * unit, 34 * unit)
          ..lineTo(3 * unit, 34 * unit)
          ..close(),
        fill(background),
      );
      canvas.drawLine(
        Offset(20 * unit, 16 * unit),
        Offset(20 * unit, 26 * unit),
        stroke(foreground, 4),
      );
      canvas.drawCircle(
        Offset(20 * unit, 30.5 * unit),
        2 * unit,
        fill(foreground),
      );
    }

    switch (type) {
      case MarkType.fishFew:
        fish(18, 20, 1.15, const Color(0xFF197BBF));
        break;
      case MarkType.fishMany:
        fish(15, 13, 0.8, const Color(0xFF197BBF));
        fish(17, 24, 0.9, const Color(0xFF2E9E5B));
        fish(14, 33, 0.7, const Color(0xFFF28C28));
        break;
      case MarkType.rocks:
        canvas.drawPath(
          Path()
            ..moveTo(4 * unit, 32 * unit)
            ..lineTo(12 * unit, 16 * unit)
            ..lineTo(20 * unit, 24 * unit)
            ..lineTo(27 * unit, 12 * unit)
            ..lineTo(36 * unit, 32 * unit)
            ..close(),
          fill(const Color(0xFF7A8A99)),
        );
        canvas.drawLine(
          Offset(12 * unit, 16 * unit),
          Offset(17 * unit, 32 * unit),
          stroke(Colors.white, 2),
        );
        canvas.drawLine(
          Offset(27 * unit, 12 * unit),
          Offset(28 * unit, 32 * unit),
          stroke(Colors.white, 2),
        );
        break;
      case MarkType.sand:
        for (var index = 0; index < 3; index++) {
          final y = (13 + index * 8) * unit;
          canvas.drawPath(
            Path()
              ..moveTo(4 * unit, y)
              ..quadraticBezierTo(12 * unit, y - 6 * unit, 20 * unit, y)
              ..quadraticBezierTo(28 * unit, y + 6 * unit, 36 * unit, y),
            stroke(const Color(0xFFE8A812), 3.6),
          );
        }
        break;
      case MarkType.wreck:
        canvas.save();
        canvas.translate(20 * unit, 22 * unit);
        canvas.rotate(-0.35);
        canvas.translate(-20 * unit, -22 * unit);
        canvas.drawPath(
          Path()
            ..moveTo(5 * unit, 26 * unit)
            ..lineTo(35 * unit, 26 * unit)
            ..lineTo(30 * unit, 34 * unit)
            ..lineTo(11 * unit, 34 * unit)
            ..close(),
          fill(const Color(0xFF8A5A3B)),
        );
        canvas.drawRect(
          Rect.fromLTWH(15 * unit, 17 * unit, 10 * unit, 9 * unit),
          fill(const Color(0xFFB07A4F)),
        );
        canvas.drawLine(
          Offset(27 * unit, 26 * unit),
          Offset(27 * unit, 8 * unit),
          stroke(const Color(0xFF2F3A44), 3),
        );
        canvas.restore();
        break;
      case MarkType.anchor:
        const color = Color(0xFF2F3A44);
        canvas.drawCircle(
          Offset(20 * unit, 8 * unit),
          4 * unit,
          stroke(color, 3),
        );
        canvas.drawLine(
          Offset(20 * unit, 12 * unit),
          Offset(20 * unit, 34 * unit),
          stroke(color, 3.4),
        );
        canvas.drawLine(
          Offset(11 * unit, 18 * unit),
          Offset(29 * unit, 18 * unit),
          stroke(color, 3.4),
        );
        canvas.drawPath(
          Path()
            ..moveTo(7 * unit, 24 * unit)
            ..quadraticBezierTo(8 * unit, 35 * unit, 20 * unit, 35 * unit)
            ..quadraticBezierTo(32 * unit, 35 * unit, 33 * unit, 24 * unit),
          stroke(color, 3.4),
        );
        canvas.drawPath(
          Path()
            ..moveTo(3 * unit, 25 * unit)
            ..lineTo(8 * unit, 21 * unit)
            ..lineTo(11 * unit, 27 * unit)
            ..close(),
          fill(color),
        );
        canvas.drawPath(
          Path()
            ..moveTo(37 * unit, 25 * unit)
            ..lineTo(32 * unit, 21 * unit)
            ..lineTo(29 * unit, 27 * unit)
            ..close(),
          fill(color),
        );
        break;
      case MarkType.danger:
        triangle(const Color(0xFFE53935), Colors.white);
        break;
      case MarkType.warning:
        triangle(const Color(0xFFFFC400), const Color(0xFF2F3A44));
        break;
      case MarkType.flagRed:
        flag(const Color(0xFFE53935));
        break;
      case MarkType.flagGreen:
        flag(const Color(0xFF2E9E5B));
        break;
      case MarkType.checkGreen:
        canvas.drawPath(
          Path()
            ..moveTo(6 * unit, 21 * unit)
            ..lineTo(16 * unit, 32 * unit)
            ..lineTo(35 * unit, 9 * unit),
          stroke(const Color(0xFF2E9E5B), 6),
        );
        break;
      case MarkType.buoy:
        buoy(const Color(0xFFE53935));
        break;
      case MarkType.buoyGreen:
        buoy(const Color(0xFF2E9E5B));
        break;
      case MarkType.lifebuoy:
        canvas.drawCircle(
          Offset(20 * unit, 20 * unit),
          16 * unit,
          fill(Colors.white),
        );
        canvas.drawCircle(
          Offset(20 * unit, 20 * unit),
          16 * unit,
          stroke(const Color(0xFFB0BEC5), 1.6),
        );
        for (var index = 0; index < 4; index++) {
          canvas.save();
          canvas.translate(20 * unit, 20 * unit);
          canvas.rotate(index * 1.5708);
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: 12.5 * unit),
            -0.55,
            1.1,
            false,
            stroke(const Color(0xFFE53935), 7),
          );
          canvas.restore();
        }
        canvas.drawCircle(
          Offset(20 * unit, 20 * unit),
          7.5 * unit,
          fill(const Color(0xFFDCE9F2)),
        );
        canvas.drawCircle(
          Offset(20 * unit, 20 * unit),
          7.5 * unit,
          stroke(const Color(0xFFB0BEC5), 1.6),
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) {
    return oldDelegate.type != type;
  }
}
