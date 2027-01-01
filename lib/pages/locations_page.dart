import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../models/waypoint.dart';
import '../utils/app_text.dart';
import '../utils/distance_formatter.dart';
import '../widgets/map_markers/mark_icon.dart';

class NameIcon extends StatelessWidget {
  final Color color;

  const NameIcon({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 18,
      child: Stack(
        children: [
          Positioned(left: 0, top: 0, child: _tri(true, 'A')),
          Positioned(left: 12, top: 0, child: _tri(false, 'Z')),
        ],
      ),
    );
  }

  Widget _tri(bool up, String letter) {
    return SizedBox(
      width: 16,
      height: 18,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(16, 18),
            painter: _TriPainter(up, color),
          ),
          Padding(
            padding: EdgeInsets.only(
              top: up ? 5 : 0,
              bottom: up ? 0 : 5,
            ),
            child: Text(
              letter,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 7,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TriPainter extends CustomPainter {
  final bool up;
  final Color color;

  _TriPainter(this.up, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const radius = 3.5;
    final path = Path();

    if (up) {
      path.moveTo(size.width / 2 - radius * 0.6, radius * 0.8);
      path.quadraticBezierTo(
        size.width / 2,
        0,
        size.width / 2 + radius * 0.6,
        radius * 0.8,
      );
      path.lineTo(size.width - radius * 0.5, size.height - radius);
      path.quadraticBezierTo(
        size.width,
        size.height,
        size.width - radius,
        size.height,
      );
      path.lineTo(radius, size.height);
      path.quadraticBezierTo(
        0,
        size.height,
        radius * 0.5,
        size.height - radius,
      );
    } else {
      path.moveTo(radius, 0);
      path.lineTo(size.width - radius, 0);
      path.quadraticBezierTo(
        size.width,
        0,
        size.width - radius * 0.5,
        radius,
      );
      path.lineTo(
        size.width / 2 + radius * 0.6,
        size.height - radius * 0.8,
      );
      path.quadraticBezierTo(
        size.width / 2,
        size.height,
        size.width / 2 - radius * 0.6,
        size.height - radius * 0.8,
      );
      path.lineTo(radius * 0.5, radius);
      path.quadraticBezierTo(0, 0, radius, 0);
    }

    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TriPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.up != up;
  }
}

class LocationsPage extends StatefulWidget {
  const LocationsPage({
    super.key,
    required this.waypoints,
    required this.selectedWaypointId,
    required this.currentPosition,
    required this.distanceUnit,
    required this.onSelect,
    required this.onDelete,
    required this.onChangeMark,
  });

  final List<Waypoint> waypoints;
  final String? selectedWaypointId;
  final ValueListenable<LatLng?> currentPosition;
  final DistanceUnit distanceUnit;
  final Future<void> Function(Waypoint waypoint) onSelect;
  final Future<void> Function(Waypoint waypoint) onDelete;
  final Future<Waypoint?> Function(Waypoint waypoint) onChangeMark;

  @override
  State<LocationsPage> createState() => _LocationsPageState();
}

class _LocationsPageState extends State<LocationsPage> {
  int selected = 1;
  bool _searchExpanded = false;
  bool _sortAscending = true;
  late final TextEditingController _searchController;
  late List<Waypoint> _waypoints;

  @override
  void initState() {
    super.initState();
    _waypoints = List<Waypoint>.of(widget.waypoints);
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectFilter(int index) {
    if (index == 0) {
      setState(() {
        if (_searchExpanded) {
          selected = 1;
          _searchExpanded = false;
          _searchController.clear();
        } else {
          selected = 0;
          _searchExpanded = true;
        }
      });
      return;
    }

    setState(() {
      if (index == 2 && selected == 2) {
        _sortAscending = !_sortAscending;
      } else {
        selected = index;
        _sortAscending = true;
      }
      _searchExpanded = false;
      _searchController.clear();
    });
  }

  double _distanceMeters(LatLng position, Waypoint waypoint) {
    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      waypoint.latitude,
      waypoint.longitude,
    );
  }

  double _bearingDegrees(LatLng position, Waypoint waypoint) {
    final bearing = Geolocator.bearingBetween(
      position.latitude,
      position.longitude,
      waypoint.latitude,
      waypoint.longitude,
    );
    return (bearing % 360 + 360) % 360;
  }

  String _formatDistance(LatLng? position, Waypoint waypoint) {
    if (position == null) return '—';

    final distance = _distanceMeters(position, waypoint);
    return formatDistance(distance, unit: widget.distanceUnit);
  }

  String _formatBearing(LatLng? position, Waypoint waypoint) {
    if (position == null) return '—';

    final bearing = _bearingDegrees(position, waypoint);
    if (!bearing.isFinite) return '—';
    final roundedDegrees = bearing.round() % 360;
    return '$roundedDegrees°';
  }

  List<Waypoint> _visibleWaypoints(LatLng? position) {
    final query = _searchController.text.trim().toLowerCase();
    final result = _waypoints.where((waypoint) {
      if (query.isEmpty) return true;
      return waypoint.name.toLowerCase().contains(query) ||
          waypoint.note.toLowerCase().contains(query);
    }).toList();

    switch (selected) {
      case 1:
        if (position != null) {
          result.sort(
            (a, b) => _distanceMeters(position, a).compareTo(
              _distanceMeters(position, b),
            ),
          );
        }
        break;
      case 2:
        result.sort((a, b) {
          final comparison =
              a.name.toLowerCase().compareTo(b.name.toLowerCase());
          return _sortAscending ? comparison : -comparison;
        });
        break;
      case 3:
        result.sort((a, b) {
          final aDate = a.createdAt;
          final bDate = b.createdAt;
          if (aDate == null) return bDate == null ? 0 : 1;
          if (bDate == null) return -1;
          return bDate.compareTo(aDate);
        });
        break;
    }

    return result;
  }

  Future<void> _select(Waypoint waypoint) async {
    try {
      await widget.onSelect(waypoint);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Unable to select waypoint: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر تعيين هذه النقطة كوجهة'))),
      );
    }
  }

  Future<void> _changeMark(Waypoint waypoint) async {
    try {
      final updated = await widget.onChangeMark(waypoint);
      if (!mounted || updated == null) return;
      setState(() {
        final index = _waypoints.indexWhere((item) => item.id == updated.id);
        if (index != -1) _waypoints[index] = updated;
      });
    } catch (error) {
      debugPrint('Unable to change waypoint marker: $error');
    }
  }

  Future<void> _delete(Waypoint waypoint) async {
    final name = waypoint.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(AppText.of(context, 'حذف الموقع')),
        content: Text(Localizations.localeOf(context).languageCode == 'ar' ? 'هل تريد حذف «$name»؟' : 'Delete “$name”?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppText.of(context, 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(AppText.of(context, 'حذف')),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await widget.onDelete(waypoint);
      if (!mounted) return;
      setState(() {
        _waypoints.removeWhere((item) => item.id == waypoint.id);
      });
    } catch (error) {
      debugPrint('Unable to delete waypoint: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر حذف الموقع'))),
      );
    }
  }

  Widget _buildFilterButton(
    int index,
    Widget Function(Color color) icon,
    String label,
  ) {
    final active = selected == index;
    const grey = Color(0xFF8A939B);
    const dark = Color(0xFF2F3A44);
    const light = Color(0xFF7A8A99);

    return GestureDetector(
      onTap: () => _selectFilter(index),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon(active ? dark : light),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                    color: active ? dark : grey,
                    height: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Container(
              width: 52,
              height: 3,
              decoration: BoxDecoration(
                color: active ? light : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      height: 52,
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: TextField(
        controller: _searchController,
        autofocus: true,
        textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: AppText.of(context, 'ابحث عن موقع محفوظ'),
          prefixIcon: const Icon(Icons.search, color: Color(0xFF7A8A99)),
          suffixIcon: IconButton(
            tooltip: AppText.of(context, 'مسح البحث'),
            onPressed: () {
              _searchController.clear();
              setState(() {});
            },
            icon: const Icon(Icons.close, color: Colors.grey),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({required bool noSearchResults}) {
    final title = AppText.of(context, noSearchResults ? 'لا توجد نتائج مطابقة' : 'لا توجد مواقع محفوظة');
    final message = noSearchResults
        ? AppText.of(context, 'جرّب البحث باسم آخر.')
        : AppText.of(context, 'اضغط MARK لحفظ موقع القارب، أو اضغط مطولاً على الخريطة لحفظ أي موقع تختاره.');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 42,
                color: Color(0xFF7A8A99),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWaypointCard(Waypoint waypoint, LatLng? currentPosition) {
    final isSelected = waypoint.id == widget.selectedWaypointId;
    final distanceText = _formatDistance(currentPosition, waypoint);
    final bearingText = _formatBearing(currentPosition, waypoint);
    final detailsText = '$distanceText  •  $bearingText';

    return Container(
      key: ValueKey(waypoint.id),
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
        key: ValueKey('waypointControlsRow-${waypoint.id}'),
        children: [
          GestureDetector(
            onTap: () => unawaited(_changeMark(waypoint)),
            child: Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: Color(0xFFDDE3E8),
                shape: BoxShape.circle,
              ),
              child: waypoint.markType == null
                  ? const Icon(
                      Icons.location_on,
                      size: 24,
                      color: Color(0xFF2F3A44),
                    )
                  : MarkIcon(
                      waypoint.markType!,
                      size: 32,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  waypoint.name,
                  textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2F3A44),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    detailsText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
                if (isSelected)
                  Text(
                    AppText.of(context, 'وجهة GOTO الحالية'),
                    textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                    style: TextStyle(
                      color: Color(0xFF537A67),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 32,
            height: 38,
            child: PopupMenuButton<String>(
              tooltip: AppText.of(context, 'خيارات الموقع'),
              padding: EdgeInsets.zero,
              iconSize: 20,
              constraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              onSelected: (value) {
                if (value == 'delete') {
                  unawaited(_delete(waypoint));
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 18),
                      SizedBox(width: 8),
                      Text(AppText.of(context, 'حذف الموقع'), textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr),
                    ],
                    ),
                  ),
                ),
              ],
              child: const Icon(
                Icons.more_vert,
                color: Color(0xFF8A939B),
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            height: 38,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7A8A99),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: () => _select(waypoint),
              child: const Text(
                'GOTO',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const light = Color(0xFF7A8A99);

    return Directionality(
      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F2F2),
        appBar: AppBar(
          backgroundColor: light,
          title: Text(
            AppText.of(context, 'المواقع'),
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        body: Column(
          children: [
            Container(
              height: 64,
              margin: const EdgeInsets.fromLTRB(10, 14, 10, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildFilterButton(
                      0,
                      (color) => Icon(Icons.search, size: 20, color: color),
                      AppText.of(context, 'بحث'),
                    ),
                    Container(width: 1, height: 32, color: Colors.grey[200]),
                    _buildFilterButton(
                      1,
                      (color) =>
                          Icon(Icons.my_location, size: 18, color: color),
                      AppText.of(context, 'الأقرب'),
                    ),
                    _buildFilterButton(
                      2,
                      (color) => NameIcon(color: color),
                      AppText.of(context, 'الاسم'),
                    ),
                    _buildFilterButton(
                      3,
                      (color) => Icon(Icons.history, size: 18, color: color),
                      AppText.of(context, 'الأحدث'),
                    ),
                  ],
                ),
              ),
            ),
            if (_searchExpanded) _buildSearchField(),
            Expanded(
              child: ValueListenableBuilder<LatLng?>(
                valueListenable: widget.currentPosition,
                builder: (context, currentPosition, _) {
                  final items = _visibleWaypoints(currentPosition);
                  if (_waypoints.isEmpty || items.isEmpty) {
                    return _buildEmptyState(
                      noSearchResults:
                          _waypoints.isNotEmpty && items.isEmpty,
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return _buildWaypointCard(items[index], currentPosition);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
