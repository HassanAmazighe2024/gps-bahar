import 'package:flutter/material.dart';

import '../models/waypoint.dart';
import '../utils/coordinate_formatter.dart';

class LocationsPage extends StatefulWidget {
  const LocationsPage({
    super.key,
    required this.waypoints,
    required this.selectedWaypointId,
    required this.onSelect,
    required this.onDelete,
  });

  final List<Waypoint> waypoints;
  final String? selectedWaypointId;
  final Future<void> Function(Waypoint waypoint) onSelect;
  final Future<void> Function(Waypoint waypoint) onDelete;

  @override
  State<LocationsPage> createState() => _LocationsPageState();
}

class _LocationsPageState extends State<LocationsPage> {
  late List<Waypoint> _waypoints;

  @override
  void initState() {
    super.initState();
    _waypoints = List<Waypoint>.of(widget.waypoints);
  }

  Future<void> _select(Waypoint waypoint) async {
    try {
      await widget.onSelect(waypoint);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر تعيين هذه النقطة كوجهة')),
      );
    }
  }

  Future<void> _delete(Waypoint waypoint) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('حذف الموقع'),
        content: Text('هل تريد حذف «${waypoint.name}»؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await widget.onDelete(waypoint);
      if (!mounted) return;
      setState(() {
        _waypoints.removeWhere((item) => item.id == waypoint.id);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حذف الموقع')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F2F2),
        appBar: AppBar(
          backgroundColor: const Color(0xFF7A8A99),
          title: const Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              'GOTO',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
          ),
        ),
        body: _waypoints.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 42,
                          color: Color(0xFF7A8A99),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'لا توجد مواقع محفوظة',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 7),
                        Text(
                          'اضغط MARK لحفظ موقع القارب، أو اضغط مطولاً على الخريطة لحفظ أي موقع تختاره.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.black54,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _waypoints.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final waypoint = _waypoints[index];
                  final isSelected =
                      waypoint.id == widget.selectedWaypointId;

                  return Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _select(waypoint),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: const BoxDecoration(
                                color: Color(0xFFDDE3E8),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.location_on,
                                color: Color(0xFF2F3A44),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    waypoint.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF2F3A44),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${formatCoordinateDdmm(waypoint.latitude, latitude: true)}\n'
                                    '${formatCoordinateDdmm(waypoint.longitude, latitude: false)}',
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.black54,
                                      height: 1.3,
                                    ),
                                  ),
                                  if (isSelected) ...[
                                    const SizedBox(height: 5),
                                    const Text(
                                      'وجهة GOTO الحالية',
                                      style: TextStyle(
                                        color: Color(0xFF537A67),
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'حذف الموقع',
                              onPressed: () => _delete(waypoint),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.black45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
