import 'package:flutter/material.dart';

class MapInfoPanel extends StatelessWidget {
  const MapInfoPanel({
    super.key,
    required this.speed,
    required this.heading,
    required this.hasDestination,
    required this.distanceToDestination,
    required this.eta,
  });

  final double speed;
  final double heading;
  final bool hasDestination;
  final double distanceToDestination;
  final String eta;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
                const Text('السرعة'),
                Text(
                  '${speed.toStringAsFixed(1)} km/h',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Column(
              children: [
                const Text('DIST / ETA'),
                Text(
                  hasDestination
                      ? '${(distanceToDestination / 1852).toStringAsFixed(2)} nm / $eta'
                      : '—',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Column(
              children: [
                const Text('الاتجاه'),
                Text(
                  '${heading.toStringAsFixed(0)}°',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
