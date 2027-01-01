import 'package:material_ui/material_ui.dart';

const _gpsBarColor = Color(0xFF7A8A99);
const _gpsDarkColor = Color(0xFF2F3A44);

class GpsBar extends StatelessWidget {
  const GpsBar({
    super.key,
    required this.satellitesInUse,
    required this.accuracyMeters,
    this.onUserTap,
  });

  final int? satellitesInUse;
  final double? accuracyMeters;
  final VoidCallback? onUserTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      color: _gpsBarColor,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
          const Text(
            'GPS BAHAR',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          SignalBars(satellites: satellitesInUse),
          const _GpsBarDivider(),
          AccuracyRings(accuracy: accuracyMeters),
          const _GpsBarDivider(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onUserTap,
            child: const CircleAvatar(
              radius: 16,
              backgroundColor: _gpsDarkColor,
              child: Icon(Icons.person, color: Colors.white, size: 20),
            ),
          ),
          ],
        ),
      ),
    );
  }
}

class _GpsBarDivider extends StatelessWidget {
  const _GpsBarDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: Colors.white.withValues(alpha: 0.4),
    );
  }
}

class SignalBars extends StatelessWidget {
  const SignalBars({super.key, required this.satellites});

  final int? satellites;

  @override
  Widget build(BuildContext context) {
    final count = satellites == null ? 0 : satellites!.clamp(0, 99);
    final lit = count >= 9
        ? 4
        : count >= 6
            ? 3
            : count >= 3
                ? 2
                : count >= 1
                    ? 1
                    : 0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (index) {
        final isActive = index < lit;
        return Container(
          key: ValueKey('gpsSignalBar$index'),
          width: 5,
          height: 7.0 + index * 4.5,
          margin: const EdgeInsets.only(right: 2),
          decoration: BoxDecoration(
            color: isActive
                ? Colors.white
                : Colors.white.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(1),
          ),
        );
      }),
    );
  }
}

class AccuracyRings extends StatelessWidget {
  const AccuracyRings({super.key, required this.accuracy});

  final double? accuracy;

  @override
  Widget build(BuildContext context) {
    final hasAccuracy = accuracy != null &&
        accuracy!.isFinite &&
        accuracy! >= 0;
    final rings = !hasAccuracy
        ? 0
        : accuracy! <= 8
            ? 2
            : accuracy! <= 20
                ? 1
                : 0;

    return SizedBox(
      width: 26,
      height: 26,
      child: CustomPaint(
        key: const ValueKey('gpsAccuracyRings'),
        painter: _RingsPainter(rings: rings, available: hasAccuracy),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter({required this.rings, required this.available});

  final int rings;
  final bool available;

  @override
  void paint(Canvas canvas, Size size) {
    if (!available) return;

    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (var index = 0; index < rings; index++) {
      canvas.drawCircle(center, 6.5 + index * 4.5, ringPaint);
    }

    canvas.drawCircle(center, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) =>
      oldDelegate.rings != rings || oldDelegate.available != available;
}
