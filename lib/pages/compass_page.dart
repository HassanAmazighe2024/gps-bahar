import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../utils/app_text.dart';


enum CompassStyle { marine, letters }

class CompassPage extends StatefulWidget {
  const CompassPage({
    super.key,
    required this.heading,
    this.targetBearing,
    required this.currentLatitude,
    required this.currentLongitude,
    required this.gpsStatus,
    required this.targetName,
    required this.fields,
    required this.valueForField,
    required this.onFieldChanged,
    required this.onGpsStatusTap,
    required this.onPage,
    required this.onMenu,
    required this.onGoto,
    required this.onMark,
  });

  final double heading;
  final double? targetBearing;
  final double? currentLatitude;
  final double? currentLongitude;
  final String gpsStatus;
  final String targetName;
  final List<String> fields;
  final String Function(String field) valueForField;
  final void Function(int index, String value) onFieldChanged;
  final VoidCallback onGpsStatusTap;
  final VoidCallback onPage;
  final VoidCallback onMenu;
  final VoidCallback onGoto;
  final VoidCallback onMark;

  @override
  State<CompassPage> createState() => _CompassPageState();
}

class _CompassPageState extends State<CompassPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _options = [
    'السرعة',
    'المسافة',
    'الاتجاه',
    'الوقت',
    'الموقع',
    'وقت الوصول',
    'الارتفاع',
    'العمق',
  ];
  static const _frameInterval = Duration(microseconds: 33333);
  static const _settleThreshold = 0.15;

  late final Ticker _ticker;
  double _displayHeading = 0;
  double _targetHeading = 0;
  double _displayTargetBearing = 0;
  double? _targetBearing;
  Duration _lastFrame = Duration.zero;
  bool _appIsActive = true;
  CompassStyle _compassStyle = CompassStyle.marine;

  double _normalise(double value) =>
      !value.isFinite || value < 0 ? 0 : value % 360;

  double _shortestAngle(double from, double to) =>
      ((to - from + 540) % 360) - 180;

  @override
  void initState() {
    super.initState();
    _targetHeading = _normalise(widget.heading);
    _displayHeading = _targetHeading;
    _targetBearing =
        widget.targetBearing == null ? null : _normalise(widget.targetBearing!);
    _displayTargetBearing = _targetBearing ?? _targetHeading;
    _ticker = createTicker(_onTick);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant CompassPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    var shouldAnimate = false;
    final nextHeading = _normalise(widget.heading);
    if (_shortestAngle(_targetHeading, nextHeading).abs() > 0.001) {
      _targetHeading = nextHeading;
      shouldAnimate = true;
    }

    if (widget.targetBearing == null) {
      _targetBearing = null;
    } else {
      final nextBearing = _normalise(widget.targetBearing!);
      if (_targetBearing == null) {
        _displayTargetBearing = _targetHeading;
        _targetBearing = nextBearing;
        shouldAnimate = true;
      } else if (_shortestAngle(_targetBearing!, nextBearing).abs() > 0.001) {
        _targetBearing = nextBearing;
        shouldAnimate = true;
      }
    }

    if (shouldAnimate && _appIsActive && !_ticker.isActive) {
      _lastFrame = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    if (!_appIsActive || !mounted) return;
    final previous = _lastFrame;
    _lastFrame = elapsed;
    if (previous != Duration.zero && elapsed - previous < _frameInterval) {
      return;
    }

    final headingDelta = _shortestAngle(_displayHeading, _targetHeading);
    final targetDelta = _targetBearing == null
        ? 0.0
        : _shortestAngle(_displayTargetBearing, _targetBearing!);
    if (headingDelta.abs() <= _settleThreshold &&
        targetDelta.abs() <= _settleThreshold) {
      setState(() {
        _displayHeading = _targetHeading;
        if (_targetBearing != null) {
          _displayTargetBearing = _targetBearing!;
        }
      });
      _ticker.stop();
      _lastFrame = Duration.zero;
      return;
    }

    setState(() {
      if (headingDelta.abs() > _settleThreshold) {
        final next = (_displayHeading + headingDelta * 0.32) % 360;
        _displayHeading = next < 0 ? next + 360 : next;
      }
      if (_targetBearing != null && targetDelta.abs() > _settleThreshold) {
        final next = (_displayTargetBearing + targetDelta * 0.22) % 360;
        _displayTargetBearing = next < 0 ? next + 360 : next;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    if (!_appIsActive) {
      if (_ticker.isActive) _ticker.stop();
      _lastFrame = Duration.zero;
    } else if (_shortestAngle(_displayHeading, _targetHeading).abs() >
            _settleThreshold ||
        (_targetBearing != null &&
            _shortestAngle(_displayTargetBearing, _targetBearing!).abs() >
                _settleThreshold)) {
      _lastFrame = Duration.zero;
      if (!_ticker.isActive) _ticker.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _chooseCompassStyle() async {
    final selected = await showModalBottomSheet<CompassStyle>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Compass background',
                style: TextStyle(
                  color: Color(0xFF2F3A44),
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              ...CompassStyle.values.map((style) {
                final isSelected = _compassStyle == style;
                final label = style == CompassStyle.marine ? 'Marine' : 'Letters';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Material(
                    color: isSelected
                        ? const Color(0xFFDDE3E8)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.pop(sheetContext, style),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              style == CompassStyle.marine
                                  ? Icons.explore_outlined
                                  : Icons.navigation_outlined,
                              color: const Color(0xFF2F3A44),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                label,
                                style: const TextStyle(
                                  color: Color(0xFF2F3A44),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle,
                                color: Color(0xFF527D78),
                                size: 19,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );

    if (selected != null && mounted && selected != _compassStyle) {
      setState(() => _compassStyle = selected);
    }
  }

  Future<void> _chooseField(int index) async {
    final icons = <String, IconData>{
      'السرعة': Icons.speed,
      'المسافة': Icons.straighten,
      'الاتجاه': Icons.explore,
      'الوقت': Icons.access_time,
      'الموقع': Icons.location_on,
      'وقت الوصول': Icons.schedule,
      'الارتفاع': Icons.trending_up,
      'العمق': Icons.waves,
    };

    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Directionality(
        textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    AppText.of(context, 'اختر المعلومة'),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                      height: 0.9,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _options.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 3.4,
                  ),
                  itemBuilder: (context, i) {
                    final option = _options[i];
                    final isSelected = widget.fields[index] == option;
                    return Material(
                      color: isSelected
                          ? const Color(0xFFDDE3E8)
                          : const Color(0xFFF2F2F2),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(sheetContext, option),
                        child: Row(
                          children: [
                            const SizedBox(width: 10),
                            Icon(
                              icons[option] ?? Icons.info,
                              size: 19,
                              color: const Color(0xFF2F3A44),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                AppText.of(context, option),
                                textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  height: 0.9,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check,
                                color: Colors.teal,
                                size: 20,
                              ),
                            const SizedBox(width: 8),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (selected != null && mounted) {
      widget.onFieldChanged(index, selected);
    }
  }

  Widget _dataBox(int index) => Expanded(
    child: GestureDetector(
      onLongPress: () => _chooseField(index),
      child: Container(
        height: 80,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(AppText.of(context, widget.fields[index]), textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr, maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 5),
            Flexible(child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(widget.valueForField(widget.fields[index]),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 17,
                  fontWeight: FontWeight.bold, color: Colors.black87)),
            )),
          ],
        ),
      ),
    ),
  );

  Widget _button(String label, IconData icon, VoidCallback onPressed) =>
      Expanded(
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            height: 56,
            margin: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFDDE3E8),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 3, offset: const Offset(0, 2)),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: const Color(0xFF2F3A44)),
                const SizedBox(height: 2),
                Text(label, style: const TextStyle(
                  color: Color(0xFF2F3A44),
                  fontWeight: FontWeight.bold, fontSize: 11)),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFFF2F2F2),
    child: SafeArea(
      child: Column(
        children: [
          Container(
            color: const Color(0xFF7A8A99),
            padding: const EdgeInsets.all(14),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: const Row(children: [
              Text('GPS BAHAR', style: TextStyle(color: Colors.white,
                fontSize: 24, fontWeight: FontWeight.bold)),
            ]),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(children: [
                      _dataBox(0), const SizedBox(width: 10), _dataBox(1),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(children: [
                      _dataBox(2), const SizedBox(width: 10), _dataBox(3),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: widget.onGpsStatusTap,
                      child: Container(
                        height: 48,
                        width: 210,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: const BorderRadius.all(
                            Radius.elliptical(110, 30)),
                        ),
                        child: Center(child: Text(
                          widget.targetName,
                          textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.black,
                            fontWeight: FontWeight.bold, fontSize: 12),
                        )),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 54,
                            width: double.infinity,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: HeadingTapePainter(
                                  heading: _displayHeading,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: LayoutBuilder(builder: (context, constraints) {
                                final side = math.min(constraints.maxWidth,
                                    constraints.maxHeight).toDouble();
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onLongPress: _chooseCompassStyle,
                                  child: SizedBox(
                                    width: side, height: side,
                                    child: RepaintBoundary(child: CustomPaint(
                                      painter: CompassPainter(
                                        heading: _displayHeading,
                                        targetBearing: _targetBearing == null
                                            ? null
                                            : _displayTargetBearing,
                                        style: _compassStyle,
                                      ),
                                    )),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 8, bottom: 28),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF8A9BA8),
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(8),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                key: const ValueKey('compassActionButtonsRow'),
                children: [
                _button('PAGE', Icons.layers_outlined, widget.onPage),
                _button('MENU', Icons.menu, widget.onMenu),
                _button('GOTO', Icons.place_outlined, widget.onGoto),
                _button('MARK', Icons.flag_outlined, widget.onMark),
                ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class HeadingTapePainter extends CustomPainter {
  const HeadingTapePainter({required this.heading});

  final double heading;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 80 || size.height < 30) return;

    final current = heading.isFinite ? heading % 360 : 0.0;
    final centerX = size.width / 2;
    final baseline = size.height - 8;
    final tickPaint = Paint()
      ..color = Colors.grey.shade700
      ..strokeWidth = 1;
    final markerPaint = Paint()
      ..color = const Color(0xFF2F3A44)
      ..style = PaintingStyle.fill;

    // Draw fixed geographic bearings and move them under the centre COG marker.
    for (var bearing = 0; bearing < 360; bearing += 5) {
      final delta = ((bearing - current + 540) % 360) - 180;
      if (delta.abs() > 90) continue;
      final x = centerX + (delta / 90) * (size.width / 2 - 12);
      final isCardinal = bearing % 90 == 0;
      final isIntercardinal = bearing % 45 == 0;
      final tickHeight = isCardinal ? 17.0 : (isIntercardinal ? 13.0 : 7.0);
      canvas.drawLine(Offset(x, baseline - tickHeight), Offset(x, baseline), tickPaint);

      if (isIntercardinal) {
        final label = switch (bearing) {
          0 => 'N',
          45 => 'NE',
          90 => 'E',
          135 => 'SE',
          180 => 'S',
          225 => 'SW',
          270 => 'W',
          315 => 'NW',
          _ => '',
        };
        _drawLabel(canvas, label, Offset(x, 10), 10);
      } else if (bearing % 30 == 0) {
        _drawLabel(canvas, '$bearing°', Offset(x, 10), 9);
      }
    }

    final marker = Path()
      ..moveTo(centerX - 6, 0)
      ..lineTo(centerX + 6, 0)
      ..lineTo(centerX, 9)
      ..close();
    canvas.drawPath(marker, markerPaint);
    canvas.drawLine(
      Offset(centerX, 9),
      Offset(centerX, baseline),
      Paint()
        ..color = const Color(0xFF2F3A44)
        ..strokeWidth = 1.4,
    );
  }

  void _drawLabel(Canvas canvas, String value, Offset center, double fontSize) {
    if (value.isEmpty) return;
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: Colors.black87,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy));
  }

  @override
  bool shouldRepaint(covariant HeadingTapePainter oldDelegate) =>
      oldDelegate.heading != heading;
}

class CompassPainter extends CustomPainter {
  const CompassPainter({
    required this.heading,
    this.targetBearing,
    this.style = CompassStyle.marine,
  });

  final double heading;
  final double? targetBearing;
  final CompassStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 50 || size.height < 50) return;
    final h = heading.isFinite && heading >= 0 ? heading % 360 : 0.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.max(10.0, math.min(size.width, size.height) / 2 - 15);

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
    canvas.rotate(-h * math.pi / 180);

    switch (style) {
      case CompassStyle.marine:
        _ticks(canvas, radius, 5, 8);
        _ticks(canvas, radius, 30, 18, width: 2);
        _numbers(canvas, radius);
        break;
      case CompassStyle.letters:
        _ticks(canvas, radius, 45, 12);
        _letters(canvas, radius);
        break;
    }
    canvas.restore();

    canvas.save();
    canvas.translate(center.dx, center.dy);
    final relativeBearing = targetBearing == null
        ? 0.0
        : ((targetBearing! - h + 540) % 360) - 180;
    canvas.rotate(relativeBearing * math.pi / 180);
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

  void _letters(Canvas c, double r) {
    const labels = <String, int>{
      'N': 0,
      'NE': 45,
      'E': 90,
      'SE': 135,
      'S': 180,
      'SW': 225,
      'W': 270,
      'NW': 315,
    };
    labels.forEach((label, degree) {
      final main = label.length == 1;
      final angle = degree * math.pi / 180;
      final position = Offset(
        math.sin(angle) * (r - 32),
        -math.cos(angle) * (r - 32),
      );
      _text(
        c,
        label,
        position,
        main ? 28 : 18,
        label == 'N' ? Colors.red : Colors.black,
      );
    });
  }

  void _ticks(
    Canvas c,
    double r,
    int step,
    double length, {
    double width = 1,
  }) {
    for (int degree = 0; degree < 360; degree += step) {
      final angle = degree * math.pi / 180;
      c.drawLine(
        Offset(
          math.sin(angle) * (r - 4),
          -math.cos(angle) * (r - 4),
        ),
        Offset(
          math.sin(angle) * (r - 4 - length),
          -math.cos(angle) * (r - 4 - length),
        ),
        Paint()
          ..color = degree == 0 ? Colors.red : Colors.black54
          ..strokeWidth = degree == 0 ? 3 : width,
      );
    }
  }

  void _numbers(Canvas c, double r) {
    for (int degree = 0; degree < 360; degree += 30) {
      final angle = degree * math.pi / 180;
      final position = Offset(
        math.sin(angle) * (r - 38),
        -math.cos(angle) * (r - 38),
      );
      _text(
        c,
        '$degree',
        position,
        16,
        degree == 0 ? Colors.red : Colors.black,
      );
    }
  }

  void _text(
    Canvas canvas,
    String value,
    Offset position,
    double fontSize,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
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
  bool shouldRepaint(covariant CompassPainter oldDelegate) =>
      oldDelegate.heading != heading ||
      oldDelegate.targetBearing != targetBearing ||
      oldDelegate.style != style;
}
