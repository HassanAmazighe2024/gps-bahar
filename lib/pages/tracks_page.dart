import 'package:material_ui/material_ui.dart';

import '../models/track.dart';
import '../services/track_service.dart';
import '../utils/app_text.dart';

class TracksPage extends StatelessWidget {
  const TracksPage({
    super.key,
    required this.trackService,
    required this.onShowOnMap,
  });

  final TrackService trackService;
  final ValueChanged<Track> onShowOnMap;

  static const Color _headerColor = Color(0xFF7A8A99);
  static const Color _backgroundColor = Color(0xFFF2F2F2);
  static const Color _ink = Color(0xFF2F3A44);

  String _twoDigits(int value) => value.toString().padLeft(2, '0');

  String _dateTime(DateTime value) {
    final local = value.toLocal();
    return '${_twoDigits(local.day)}/${_twoDigits(local.month)}/${local.year}'
        '   ${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
  }

  Future<void> _confirmDeleteTrack(BuildContext context, Track track) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(AppText.of(context, 'حذف المسار')),
        content: Text(
          '${AppText.of(context, 'هل تريد حذف المسار')} «${track.name}»؟',
          textDirection: Localizations.localeOf(context).languageCode == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
        ),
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

    if (confirmed != true) return;
    try {
      await trackService.deleteTrack(track.id);
    } catch (error) {
      debugPrint('Unable to delete saved track: $error');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر حذف المسار'))),
      );
    }
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(AppText.of(context, 'حذف جميع المسارات')),
        content: Text(
          AppText.of(
            context,
            'سيتم حذف كل المسارات المحفوظة. لن يتأثر التسجيل الجاري.',
          ),
          textDirection: Localizations.localeOf(context).languageCode == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppText.of(context, 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(AppText.of(context, 'حذف الكل')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await trackService.deleteAllSavedTracks();
    } catch (error) {
      debugPrint('Unable to delete all saved tracks: $error');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر حذف المسارات'))),
      );
    }
  }

  Widget _trackCard(
    BuildContext context,
    Track track, {
    required bool active,
  }) {
    final color = Color(track.colorValue);
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  active ? Icons.radio_button_checked : Icons.route_outlined,
                  color: color,
                  size: 27,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active
                          ? AppText.of(context, 'تسجيل جارٍ')
                          : track.name,
                      textDirection:
                          isArabic ? TextDirection.rtl : TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _dateTime(track.startedAt),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black54,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!active && track.endedAt != null) ...[
                      const SizedBox(height: 3),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${AppText.of(context, 'إلى')}: ${_dateTime(track.endedAt!)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                    if (active) ...[
                      const SizedBox(height: 3),
                      Text(
                        AppText.of(context, 'سيُستأنف حفظ النقاط عند عودة GPS'),
                        textDirection:
                            isArabic ? TextDirection.rtl : TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!active)
                IconButton(
                  tooltip: AppText.of(context, 'حذف'),
                  onPressed: () => _confirmDeleteTrack(context, track),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Color(0xFF8E1F1F),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: () => onShowOnMap(track),
              icon: const Icon(Icons.map_outlined, size: 19),
              label: Text(
                AppText.of(context, 'عرض على الخريطة'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                side: BorderSide(color: Colors.grey.shade300),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection:
          Localizations.localeOf(context).languageCode == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
      child: AnimatedBuilder(
        animation: trackService,
        builder: (context, _) {
          final tracks = trackService.tracks;
          final activeTrack = trackService.activeTrack;

          return Scaffold(
            backgroundColor: _backgroundColor,
            appBar: AppBar(
              backgroundColor: _headerColor,
              title: Text(
                AppText.of(context, 'سجل المسارات'),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              actions: [
                IconButton(
                  tooltip: AppText.of(context, 'حذف جميع المسارات'),
                  onPressed: tracks.isEmpty
                      ? null
                      : () => _confirmDeleteAll(context),
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              ],
            ),
            body: tracks.isEmpty && activeTrack == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.route_outlined,
                            size: 54,
                            color: Color(0xFF8A9BA8),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppText.of(context, 'لا توجد مسارات محفوظة'),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppText.of(
                              context,
                              'ابدأ التسجيل من الخريطة ليظهر المسار هنا بعد حفظه.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: tracks.length + (activeTrack == null ? 0 : 1),
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (activeTrack != null && index == 0) {
                        return _trackCard(
                          context,
                          activeTrack,
                          active: true,
                        );
                      }
                      final trackIndex =
                          index - (activeTrack == null ? 0 : 1);
                      return _trackCard(
                        context,
                        tracks[trackIndex],
                        active: false,
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}
