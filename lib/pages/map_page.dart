import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../utils/app_text.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../models/waypoint.dart';
import '../utils/coordinate_formatter.dart';

/// صفحة الخريطة وفق تصميم DartPad، مع إبقاء مصدر الموقع والنقاط والوجهة
/// في HomePage حتى تبقى بيانات الملاحة مشتركة بين الصفحات.
class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.mapController,
    required this.currentPos,
    required this.destinationPos,
    required this.waypoints,
    required this.heading,
    required this.valueForField,
    required this.coordinateFormat,
    required this.onMapLongPress,
    required this.onPage,
    required this.onMenu,
    required this.onGoto,
    required this.onMark,
    required this.onMyLocation,
  });

  final MapController mapController;
  final LatLng? currentPos;
  final LatLng? destinationPos;
  final List<Waypoint> waypoints;
  final double heading;
  final String Function(String field) valueForField;
  final CoordinateFormat coordinateFormat;
  final void Function(LatLng position) onMapLongPress;
  final VoidCallback onPage;
  final VoidCallback onMenu;
  final VoidCallback onGoto;
  final VoidCallback onMark;
  final VoidCallback onMyLocation;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  List<String> fields = ['السرعة', 'المسافة', 'الاتجاه'];
  final List<String> options = [
    'السرعة',
    'المسافة',
    'الاتجاه',
    'الوقت',
    'خط العرض',
    'خط الطول',
    'الارتفاع',
    'العمق',
  ];

  void _choose(int index) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 240,
            margin: const EdgeInsets.only(bottom: 100),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: options.map((opt) {
                  final sel = fields[index] == opt;
                  return Directionality(
                    textDirection: TextDirection.ltr,
                    child: ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 18),
                    title: Text(
                      AppText.of(context, opt),
                      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: sel
                            ? const Color(0xFF7A8A99)
                            : Colors.black,
                      ),
                    ),
                    trailing: sel
                        ? const Icon(
                            Icons.check,
                            color: Color(0xFF7A8A99),
                            size: 20,
                          )
                        : null,
                    onTap: () {
                      setState(() => fields[index] = opt);
                      Navigator.pop(context);
                    },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _value(String field) {
    final value = widget.valueForField(field);
    if (field == 'المسافة' && value == '—') return '—';
    if (field == 'الاتجاه' && widget.currentPos == null) return '—';
    return value;
  }

  Widget _box(int index) {
    return Expanded(
      child: GestureDetector(
        onLongPress: () => _choose(index),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                AppText.of(context, fields[index]),
                textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 5),
              Text(
                _value(fields[index]),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coordinateCard() {
    final position = widget.currentPos;
    final text = position == null
        ? '—\n—'
        : '${formatCoordinate(
            position.latitude,
            latitude: true,
            format: widget.coordinateFormat,
          )}\n'
            '${formatCoordinate(
              position.longitude,
              latitude: false,
              format: widget.coordinateFormat,
            )}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        text,
        textDirection: TextDirection.ltr,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2F3A44),
          height: 1.3,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF2F2F2),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              color: const Color(0xFF7A8A99),
              padding: const EdgeInsets.all(14),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                children: [
                  const Text(
                    'GPS BAHAR',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: widget.onPage,
                    child: const Icon(
                      Icons.explore_outlined,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ],
              ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                      children: [
                        _box(0),
                        const SizedBox(width: 10),
                        _box(1),
                        const SizedBox(width: 10),
                        _box(2),
                      ],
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
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(
                            children: [
                              FlutterMap(
                                mapController: widget.mapController,
                                options: MapOptions(
                                  initialCenter: widget.currentPos ??
                                      const LatLng(23.7136, -15.9355),
                                  initialZoom: 13,
                                  onLongPress: (tapPosition, point) =>
                                      widget.onMapLongPress(point),
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate:
                                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName:
                                        'com.bahar.gps.gps_bahar',
                                  ),
                                  if (widget.destinationPos != null &&
                                      widget.currentPos != null)
                                    PolylineLayer(
                                      polylines: [
                                        Polyline(
                                          points: [
                                            widget.currentPos!,
                                            widget.destinationPos!,
                                          ],
                                          color: Colors.red,
                                          strokeWidth: 3,
                                        ),
                                      ],
                                    ),
                                  MarkerLayer(
                                    markers: [
                                      ...widget.waypoints.map(
                                        (waypoint) => Marker(
                                          point: LatLng(
                                            waypoint.latitude,
                                            waypoint.longitude,
                                          ),
                                          width: 60,
                                          height: 60,
                                          child: Tooltip(
                                            message: waypoint.name,
                                            child: const Icon(
                                              Icons.location_on,
                                              color: Colors.blue,
                                              size: 40,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (widget.destinationPos != null)
                                        Marker(
                                          point: widget.destinationPos!,
                                          width: 52,
                                          height: 52,
                                          child: const Icon(
                                            Icons.flag,
                                            color: Colors.red,
                                            size: 42,
                                          ),
                                        ),
                                      if (widget.currentPos != null)
                                        Marker(
                                          point: widget.currentPos!,
                                          width: 36,
                                          height: 50,
                                          child: Transform.rotate(
                                            angle:
                                                widget.heading * math.pi / 180,
                                            child: const CustomPaint(
                                              size: Size(36, 50),
                                              painter: ShipPainter(),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                child: Column(
                                  children: [
                                    const Text(
                                      'N',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2F3A44),
                                      ),
                                    ),
                                    CustomPaint(
                                      size: const Size(18, 24),
                                      painter: NorthTrianglePainter(),
                                    ),
                                  ],
                                ),
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.95),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                    ),
                                  ),
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    onPressed: widget.onMyLocation,
                                    icon: const Icon(
                                      Icons.my_location,
                                      size: 22,
                                      color: Color(0xFF2F3A44),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 10,
                                left: 10,
                                child: _coordinateCard(),
                              ),
                            ],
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
                  key: const ValueKey('mapActionButtonsRow'),
                  children: [
                    Expanded(child: _btn('PAGE', Icons.layers_outlined, widget.onPage)),
                    Expanded(child: _btn('MENU', Icons.menu, widget.onMenu)),
                    Expanded(child: _btn('GOTO', Icons.place_outlined, widget.onGoto)),
                    Expanded(child: _btn('MARK', Icons.flag_outlined, widget.onMark)),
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

  Widget _btn(String label, IconData icon, VoidCallback onPressed) {
    return Container(
      height: 56,
      margin: const EdgeInsets.all(3),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFDDE3E8),
          foregroundColor: const Color(0xFF2F3A44),
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.12),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: const Color(0xFF2F3A44)),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF2F3A44),
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ShipPainter extends CustomPainter {
  const ShipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.42, h * 0.06)
      ..quadraticBezierTo(w * 0.50, 0, w * 0.58, h * 0.06)
      ..cubicTo(w * 0.68, h * 0.32, w * 0.86, h * 0.62, w * 0.96, h * 0.88)
      ..quadraticBezierTo(w, h, w * 0.88, h)
      ..lineTo(w * 0.12, h)
      ..quadraticBezierTo(0, h, w * 0.04, h * 0.88)
      ..cubicTo(w * 0.14, h * 0.62, w * 0.32, h * 0.32, w * 0.42, h * 0.06)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF197BBF)
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class NorthTrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF2F3A44));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
