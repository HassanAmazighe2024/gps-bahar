import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../models/app_settings.dart';
import '../utils/app_text.dart';
import '../widgets/gps_bar.dart';

class CompassPage extends StatefulWidget {
  const CompassPage({
    super.key,
    required this.heading,
    this.targetBearing,
    required this.currentLatitude,
    required this.currentLongitude,
    required this.gpsStatus,
    this.satellitesInUse,
    this.gpsAccuracyMeters,
    required this.targetName,
    required this.fields,
    required this.valueForField,
    required this.onFieldChanged,
    required this.compassStyle,
    required this.onCompassStyleChanged,
    required this.onGpsStatusTap,
    required this.onPage,
    required this.onMenu,
    required this.onGoto,
    required this.onMark,
    this.onUserTap,
  });

  final double heading;
  final double? targetBearing;
  final double? currentLatitude;
  final double? currentLongitude;
  final String gpsStatus;
  final int? satellitesInUse;
  final double? gpsAccuracyMeters;
  final String targetName;
  final List<String> fields;
  final String Function(String field) valueForField;
  final void Function(int index, String value) onFieldChanged;
  final CompassStyle compassStyle;
  final ValueChanged<CompassStyle> onCompassStyleChanged;
  final VoidCallback onGpsStatusTap;
  final VoidCallback onPage;
  final VoidCallback onMenu;
  final VoidCallback onGoto;
  final VoidCallback onMark;
  final VoidCallback? onUserTap;

  @override
  State<CompassPage> createState() => _CompassPageState();
}

class _CompassPageState extends State<CompassPage> {
  static const _options = AppSettings.availableCompassFields;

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
              Text(
                AppText.of(context, 'خلفية البوصلة'),
                style: TextStyle(
                  color: Color(0xFF2F3A44),
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              ...CompassStyle.values.map((style) {
                final isSelected = widget.compassStyle == style;
                final label = switch (style) {
                  CompassStyle.numbers => AppText.of(context, 'الأرقام'),
                  CompassStyle.letters => AppText.of(context, 'الحروف'),
                  CompassStyle.marine => AppText.of(context, 'بحري'),
                };
                final icon = switch (style) {
                  CompassStyle.numbers => Icons.format_list_numbered,
                  CompassStyle.letters => Icons.navigation_outlined,
                  CompassStyle.marine => Icons.explore_outlined,
                };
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
                              icon,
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

    if (selected != null && mounted && selected != widget.compassStyle) {
      widget.onCompassStyleChanged(selected);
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
      'الوجهة': Icons.navigation,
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
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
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
                                  textDirection:
                                      Localizations.localeOf(context)
                                                  .languageCode ==
                                              'ar'
                                          ? TextDirection.rtl
                                          : TextDirection.ltr,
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

  Widget _dataBox(int index) {
    final field = widget.fields[index];
    final bearing = widget.targetBearing;
    final bearingAngle =
        bearing != null && bearing.isFinite && widget.heading.isFinite
            ? (((bearing - widget.heading + 540) % 360) - 180) *
                math.pi /
                180
            : 0.0;

    return Expanded(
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
              Text(
                AppText.of(context, field),
                textDirection: Localizations.localeOf(context).languageCode == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (field == 'الوجهة' && bearing != null && bearing.isFinite)
                        Transform.rotate(
                          angle: bearingAngle,
                          child: const Icon(
                            Icons.navigation,
                            size: 18,
                            color: Colors.black87,
                          ),
                        ),
                      if (field == 'الوجهة' && bearing != null && bearing.isFinite)
                        const SizedBox(width: 4),
                      Text(
                        widget.valueForField(field),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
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
    );
  }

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
          GpsBar(
            satellitesInUse: widget.satellitesInUse,
            accuracyMeters: widget.gpsAccuracyMeters,
            onUserTap: widget.onUserTap,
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
                      child: Center(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final side = math.min(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            ).toDouble();
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onLongPress: _chooseCompassStyle,
                              child: SizedBox(
                                width: side,
                                height: side,
                                child: RepaintBoundary(
                                  child: _AnimatedCompassDial(
                                    heading: widget.heading,
                                    targetBearing: widget.targetBearing,
                                    style: widget.compassStyle,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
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

class _AnimatedCompassDial extends StatefulWidget {
  const _AnimatedCompassDial({
    required this.heading,
    required this.targetBearing,
    required this.style,
  });

  final double heading;
  final double? targetBearing;
  final CompassStyle style;

  @override
  State<_AnimatedCompassDial> createState() => _AnimatedCompassDialState();
}

class _AnimatedCompassDialState extends State<_AnimatedCompassDial>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _settleThreshold = 0.15;
  static const _headingTimeConstantSeconds = 0.075;

  late final Ticker _ticker;
  double _displayHeading = 0;
  double _targetHeading = 0;
  double _displayTargetBearing = 0;
  double? _targetBearing;
  Duration _lastFrame = Duration.zero;
  bool _appIsActive = true;

  double _normalise(double value) {
    if (!value.isFinite) return 0;
    return (value % 360 + 360) % 360;
  }

  double _shortestAngle(double from, double to) =>
      ((to - from + 540) % 360) - 180;

  @override
  void initState() {
    super.initState();
    _targetHeading = _normalise(widget.heading);
    _displayHeading = _targetHeading;
    _targetBearing = widget.targetBearing == null
        ? null
        : _normalise(widget.targetBearing!);
    _displayTargetBearing = _targetBearing ?? _targetHeading;
    _ticker = createTicker(_onTick);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant _AnimatedCompassDial oldWidget) {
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
    final frameSeconds = previous == Duration.zero
        ? 1 / 60
        : ((elapsed - previous).inMicroseconds / 1000000)
            .clamp(0.0, 0.1)
            .toDouble();
    final interpolation =
        1 - math.exp(-frameSeconds / _headingTimeConstantSeconds);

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
        final next = (_displayHeading + headingDelta * interpolation) % 360;
        _displayHeading = next < 0 ? next + 360 : next;
      }
      if (_targetBearing != null && targetDelta.abs() > _settleThreshold) {
        final next =
            (_displayTargetBearing + targetDelta * interpolation) % 360;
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

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: CompassPainter(
          heading: _displayHeading,
          targetBearing:
              _targetBearing == null ? null : _displayTargetBearing,
          style: widget.style,
        ),
      );
}

class CompassPainter extends CustomPainter {
  const CompassPainter({
    required this.heading,
    this.targetBearing,
    this.style = CompassStyle.numbers,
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
      case CompassStyle.numbers:
        _ticks(canvas, radius, 5, 8);
        _ticks(canvas, radius, 30, 18, width: 2);
        _numbers(canvas, radius);
        break;
      case CompassStyle.letters:
        _ticks(canvas, radius, 45, 12);
        _letters(canvas, radius);
        break;
      case CompassStyle.marine:
        _ticks(canvas, radius, 5, 8);
        _ticks(canvas, radius, 30, 18, width: 2);
        _marineNumbers(canvas, radius, h);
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

    // Fixed movement-direction marker above the compass rose.
    _headingMarker(canvas, center, radius);
  }

  void _headingMarker(Canvas canvas, Offset center, double radius) {
    final top = center.dy - radius;
    final bar = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, top - 7),
        width: 5,
        height: 16,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(bar, Paint()..color = const Color(0xFF36BDFB));
    canvas.drawCircle(
      Offset(center.dx, top + 3),
      3,
      Paint()..color = const Color(0xFF36BDFB),
    );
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

  void _marineNumbers(Canvas c, double r, double h) {
    const letterSize = 20.0;
    const cardinalNumberSize = 20.0;
    const numberSize = 14.0;
    const cardinals = {0: 'N', 180: 'S'};
    const stacked = {90: 'E', 270: 'W'};

    for (int degree = 0; degree < 360; degree += 30) {
      final angle = degree * math.pi / 180;
      final isCardinal =
          cardinals.containsKey(degree) || stacked.containsKey(degree);
      final distance = isCardinal ? r - 40 : r - 38;
      final position = Offset(
        math.sin(angle) * distance,
        -math.cos(angle) * distance,
      );

      c.save();
      c.translate(position.dx, position.dy);
      c.rotate(h * math.pi / 180);

      if (stacked.containsKey(degree)) {
        _text(c, stacked[degree]!, const Offset(0, -12), letterSize, Colors.black);
        _text(
          c,
          '$degree',
          const Offset(0, 12),
          cardinalNumberSize,
          Colors.black,
        );
      } else if (cardinals.containsKey(degree)) {
        final color = degree == 0 ? Colors.red : Colors.black;
        final gap = degree == 0 ? 10.0 : 14.0;
        _text(
          c,
          '$degree',
          Offset(-gap, 0),
          cardinalNumberSize,
          color,
        );
        _text(
          c,
          cardinals[degree]!,
          Offset(gap, 0),
          letterSize,
          color,
        );
      } else {
        _text(c, '$degree', Offset.zero, numberSize, Colors.black);
      }
      c.restore();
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
