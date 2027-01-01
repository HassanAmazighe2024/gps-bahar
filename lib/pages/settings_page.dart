import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../utils/app_text.dart';
import '../services/app_settings_service.dart';
import '../utils/coordinate_formatter.dart';
import '../utils/distance_formatter.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.controller,
  });

  final AppSettingsController controller;

  static const Color _headerColor = Color(0xFF7A8A99);
  static const Color _backgroundColor = Color(0xFFF2F2F2);
  static const Color _textColor = Color(0xFF2F3A44);

  String _distanceLabel(BuildContext context, DistanceUnit unit) {
    switch (unit) {
      case DistanceUnit.kilometres:
        return AppText.of(context, 'كيلومتر (km)');
      case DistanceUnit.nautical:
        return AppText.of(context, 'ميل بحري (NM)');
      case DistanceUnit.internationalMiles:
        return AppText.of(context, 'ميل دولي (mi)');
    }
  }

  String _coordinateLabel(BuildContext context, CoordinateFormat format) {
    switch (format) {
      case CoordinateFormat.decimalDegrees:
        return AppText.of(context, 'درجات عشرية  (DD.DDDDD°)');
      case CoordinateFormat.degreesDecimalMinutes:
        return AppText.of(context, 'درجات ودقائق عشرية  (DD° MM.MMM′)');
      case CoordinateFormat.degreesMinutesSeconds:
        return AppText.of(context, 'درجات ودقائق وثوانٍ  (DD° MM′ SS.S″)');
    }
  }

  String _brightnessLabel(BuildContext context, BrightnessMode mode) {
    switch (mode) {
      case BrightnessMode.system:
        return AppText.of(context, 'حسب الهاتف');
      case BrightnessMode.daylight:
        return AppText.of(context, 'نهاري — أقصى سطوع');
      case BrightnessMode.standard:
        return AppText.of(context, 'عادي');
      case BrightnessMode.night:
        return AppText.of(context, 'ليلي');
    }
  }

  Future<T?> _choose<T>({
    required BuildContext context,
    required String title,
    required T selected,
    required List<T> options,
    required String Function(T value) labelOf,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Directionality(
        textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: _textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ...options.map((option) {
                  final isSelected = option == selected;
                  return Directionality(
                    textDirection: TextDirection.ltr,
                    child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: Text(
                      labelOf(option),
                      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w900 : FontWeight.w600,
                        color: isSelected ? _headerColor : _textColor,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle,
                            color: _headerColor, size: 21)
                        : const Icon(Icons.circle_outlined,
                            color: Colors.black26, size: 21),
                    onTap: () => Navigator.of(sheetContext).pop(option),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _settingTile({
    required BuildContext context,
    required String title,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: Localizations.localeOf(context).languageCode == 'ar'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: _textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  onTap == null ? Icons.lock_outline : Icons.chevron_right,
                  color: Colors.black38,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _resetSettings(BuildContext context) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(AppText.of(context, 'إعادة الضبط')),
        content: Text(
          AppText.of(context, 'ستعود اللغة ووحدات المسافة وتنسيق الإحداثيات والسطوع ونمط البوصلة والخانات الأربع إلى الإعدادات الافتراضية. لن تُحذف المواقع المحفوظة.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppText.of(context, 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppText.of(context, 'إعادة ضبط')),
          ),
        ],
      ),
    );

    if (approved != true) return;
    await controller.reset();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppText.of(context, 'تمت إعادة ضبط الإعدادات'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        return Directionality(
          textDirection: settings.language == AppLanguage.arabic ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: _backgroundColor,
            appBar: AppBar(
              backgroundColor: _headerColor,
              title: Text(
                AppText.of(context, 'الإعدادات'),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                  height: 0.9,
                ),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _settingTile(
                  context: context,
                  title: AppText.of(context, 'اللغة والأرقام'),
                  onTap: () async {
                    final value = await _choose<AppLanguage>(
                      context: context,
                      title: AppText.of(context, 'اختر اللغة'),
                      selected: settings.language,
                      options: AppLanguage.values,
                      labelOf: (language) => language == AppLanguage.arabic
                          ? AppText.of(context, 'العربية')
                          : AppText.of(context, 'الإنجليزية'),
                    );
                    if (value != null) await controller.setLanguage(value);
                  },
                ),
                const SizedBox(height: 10),
                _settingTile(
                  context: context,
                  title: AppText.of(context, 'وحدات المسافة'),
                  onTap: () async {
                    final value = await _choose<DistanceUnit>(
                      context: context,
                      title: AppText.of(context, 'وحدة المسافة الطويلة'),
                      selected: settings.distanceUnit,
                      options: DistanceUnit.values,
                      labelOf: (value) => _distanceLabel(context, value),
                    );
                    if (value != null) await controller.setDistanceUnit(value);
                  },
                ),
                const SizedBox(height: 10),
                _settingTile(
                  context: context,
                  title: AppText.of(context, 'تنسيق الإحداثيات'),
                  onTap: () async {
                    final value = await _choose<CoordinateFormat>(
                      context: context,
                      title: AppText.of(context, 'تنسيق الإحداثيات'),
                      selected: settings.coordinateFormat,
                      options: CoordinateFormat.values,
                      labelOf: (value) => _coordinateLabel(context, value),
                    );
                    if (value != null) {
                      await controller.setCoordinateFormat(value);
                    }
                  },
                ),
                const SizedBox(height: 10),
                _settingTile(
                  context: context,
                  title: AppText.of(context, 'سطوع الشاشة'),
                  onTap: () async {
                    final value = await _choose<BrightnessMode>(
                      context: context,
                      title: AppText.of(context, 'وضع السطوع'),
                      selected: settings.brightnessMode,
                      options: BrightnessMode.values,
                      labelOf: (value) => _brightnessLabel(context, value),
                    );
                    if (value != null) {
                      await controller.setBrightnessMode(value);
                    }
                  },
                ),
                const SizedBox(height: 10),
                _settingTile(
                  context: context,
                  title: AppText.of(context, 'الصوت'),
                  onTap: null,
                ),
                const SizedBox(height: 10),
                _settingTile(
                  context: context,
                  title: AppText.of(context, 'إعادة ضبط'),
                  onTap: () => _resetSettings(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
