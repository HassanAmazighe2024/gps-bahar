import 'package:material_ui/material_ui.dart';

import '../services/app_settings_service.dart';
import '../utils/app_text.dart';
import 'calendar_page.dart';
import 'data_page.dart';
import 'settings_page.dart';
import 'system_info_page.dart';

/// Main dashboard opened from the MENU button.
///
/// Compass and map actions return to the existing live screens. Their GPS
/// state remains owned by HomePage and is not duplicated here.
class GeneralPage extends StatelessWidget {
  const GeneralPage({
    super.key,
    required this.onOpenCompass,
    required this.onOpenMap,
    required this.onOpenOfflineMaps,
    required this.onOpenWaypoints,
    required this.onOpenTracks,
    required this.onExportData,
    required this.settingsController,
  });

  final VoidCallback onOpenCompass;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenOfflineMaps;
  final VoidCallback onOpenWaypoints;
  final VoidCallback onOpenTracks;
  final VoidCallback onExportData;
  final AppSettingsController settingsController;

  static const Color headerColor = Color(0xFF7A8A99);
  static const Color bgColor = Color(0xFFF2F2F2);
  static const Color iconBg = Color(0xFFDDE3E8);

  static const TextStyle titleStyle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w900,
    letterSpacing: -1,
    height: 0.9,
    color: Colors.black,
  );

  static const TextStyle subStyle = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 0,
    height: 0.9,
    color: Colors.grey,
  );

  @override
  Widget build(BuildContext context) {
    final items = [
      _DashboardItem(
        AppText.of(context, 'الإعدادات'),
        'SETTINGS',
        Icons.settings,
        page: SettingsPage(controller: settingsController),
      ),
      _DashboardItem(
        AppText.of(context, 'إدارة البيانات'),
        'DATA MANAGEMENT',
        Icons.folder,
        page: DataPage(
          onOpenWaypoints: onOpenWaypoints,
          onOpenTracks: onOpenTracks,
          onExportData: onExportData,
        ),
      ),
      _DashboardItem(
        AppText.of(context, 'التقويم البحري'),
        'CALENDAR & MARINE',
        Icons.calendar_month,
        page: const CalendarPage(),
      ),
      _DashboardItem(
        AppText.of(context, 'البوصلة والملاحة'),
        'COMPASS',
        Icons.explore,
        onTap: onOpenCompass,
      ),
      _DashboardItem(
        AppText.of(context, 'الخريطة والجهاز'),
        'MAP & DEVICE',
        Icons.map,
        onTap: onOpenMap,
      ),
      _DashboardItem(
        AppText.of(context, 'خرائط دون اتصال'),
        'OFFLINE MAPS',
        Icons.download_for_offline,
        onTap: onOpenOfflineMaps,
      ),
      _DashboardItem(
        AppText.of(context, 'معلومات النظام'),
        'SYSTEM INFO',
        Icons.info,
        page: const SystemInfoPage(),
      ),
    ];

    return Directionality(
      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: headerColor,
          title: const Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              'GPS BAHAR',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 22,
                letterSpacing: -1,
                height: 0.9,
              ),
            ),
          ),
        ),
        body: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 1.0,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (item.onTap != null) {
                    Navigator.of(context).pop();
                    item.onTap!();
                    return;
                  }

                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => item.page!,
                    ),
                  );
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: iconBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.icon,
                        size: 28,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(item.sub, style: subStyle),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.title,
                      textAlign: TextAlign.center,
                      style: titleStyle,
                      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        ),
      ),
    );
  }
}

class _DashboardItem {
  const _DashboardItem(
    this.title,
    this.sub,
    this.icon, {
    this.page,
    this.onTap,
  });

  final String title;
  final String sub;
  final IconData icon;
  final Widget? page;
  final VoidCallback? onTap;
}
