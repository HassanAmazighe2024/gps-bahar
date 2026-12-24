import 'package:flutter/material.dart';

class MapControls extends StatelessWidget {
  const MapControls({
    super.key,
    required this.onSetStart,
    required this.onChooseDestination,
    required this.onAddPoint,
    required this.onReturnToStart,
  });

  final VoidCallback onSetStart;
  final VoidCallback onChooseDestination;
  final VoidCallback onAddPoint;
  final VoidCallback onReturnToStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        FloatingActionButton.extended(
          heroTag: 'fab_start',
          onPressed: onSetStart,
          label: const Text('نقطة البداية'),
          icon: const Icon(Icons.flag),
        ),
        const SizedBox(height: 10),
        FloatingActionButton.extended(
          heroTag: 'fab_dest',
          onPressed: onChooseDestination,
          label: const Text('اختيار الوجهة'),
          icon: const Icon(Icons.flag_outlined),
        ),
        const SizedBox(height: 10),
        FloatingActionButton.extended(
          heroTag: 'fab_add_point',
          onPressed: onAddPoint,
          label: const Text('سجل نقطة صيد'),
          icon: const Icon(Icons.add_location),
        ),
        const SizedBox(height: 10),
        FloatingActionButton.extended(
          heroTag: 'fab_back_start',
          onPressed: onReturnToStart,
          label: const Text('العودة للبداية'),
          icon: const Icon(Icons.home),
        ),
      ],
    );
  }
}
