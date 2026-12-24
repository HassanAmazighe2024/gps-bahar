import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/compass_widget.dart';
import '../widgets/data_box.dart';

class CompassPage extends StatelessWidget {
  const CompassPage({
    super.key,
    required this.fields,
    required this.fieldValue,
    required this.onFieldLongPress,
    required this.gpsStatus,
    required this.currentPosition,
    required this.onGpsStatusTap,
    required this.heading,
    required this.onOpenMap,
    required this.onShowMenu,
    required this.onShowGpsDetails,
    required this.onAddPoint,
  });

  final List<String> fields;
  final String Function(String field) fieldValue;
  final ValueChanged<int> onFieldLongPress;
  final String gpsStatus;
  final LatLng? currentPosition;
  final VoidCallback onGpsStatusTap;
  final double heading;
  final VoidCallback onOpenMap;
  final VoidCallback onShowMenu;
  final VoidCallback onShowGpsDetails;
  final VoidCallback onAddPoint;

  Widget _controlButton(String label, IconData icon, VoidCallback onPressed) {
    return Expanded(
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          height: 56,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xFFDDE3E8),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 3,
                offset: const Offset(0, 2),
              ),
            ],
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
              child: const Row(
                children: [
                  Text(
                    'GPS BAHAR',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        DataBox(
                          title: fields[0],
                          value: fieldValue(fields[0]),
                          onLongPress: () => onFieldLongPress(0),
                        ),
                        const SizedBox(width: 10),
                        DataBox(
                          title: fields[1],
                          value: fieldValue(fields[1]),
                          onLongPress: () => onFieldLongPress(1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        DataBox(
                          title: fields[2],
                          value: fieldValue(fields[2]),
                          onLongPress: () => onFieldLongPress(2),
                        ),
                        const SizedBox(width: 10),
                        DataBox(
                          title: fields[3],
                          value: fieldValue(fields[3]),
                          onLongPress: () => onFieldLongPress(3),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: onGpsStatusTap,
                        child: Container(
                          height: 48,
                          width: 210,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: const BorderRadius.all(
                              Radius.elliptical(110, 30),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              currentPosition == null
                                  ? 'GPS: $gpsStatus'
                                  : 'GPS: ${currentPosition!.latitude.toStringAsFixed(4)}, ${currentPosition!.longitude.toStringAsFixed(4)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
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
                          child: CompassWidget(heading: heading),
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
                child: Row(
                  children: [
                    _controlButton('PAGE', Icons.layers_outlined, onOpenMap),
                    _controlButton('MENU', Icons.menu, onShowMenu),
                    _controlButton('ENTER', Icons.check, onShowGpsDetails),
                    _controlButton('MARK', Icons.flag_outlined, onAddPoint),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
