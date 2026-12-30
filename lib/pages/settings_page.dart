import 'package:flutter/material.dart';

import '../models/app_settings.dart';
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

  String _distanceLabel(DistanceUnit unit) {
    switch (unit) {
      case DistanceUnit.kilometres:
        return 'كيلومتر (km)';
      case DistanceUnit.nautical:
        return 'ميل بحري (NM)';
      case DistanceUnit.internationalMiles:
        return 'ميل دولي (mi)';
    }
  }

  String _coordinateLabel(CoordinateFormat format) {
    switch (format) {
      case CoordinateFormat.decimalDegrees:
        return 'درجات عشرية  (DD.DDDDD°)';
      case CoordinateFormat.degreesDecimalMinutes:
        return 'درجات ودقائق عشرية  (DD° MM.MMM′)';
      case CoordinateFormat.degreesMinutesSeconds:
        return 'درجات ودقائق وثوانٍ  (DD° MM′ SS.S″)';
    }
  }

  String _brightnessLabel(BrightnessMode mode) {
    switch (mode) {
      case BrightnessMode.system:
        return 'حسب الهاتف';
      case BrightnessMode.daylight:
        return 'نهاري — أقصى سطوع';
      case BrightnessMode.standard:
        return 'عادي';
      case BrightnessMode.night:
        return 'ليلي';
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
        textDirection: TextDirection.rtl,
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
                      textDirection: TextDirection.rtl,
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
    required IconData icon,
    required String title,
    required String value,
    required String description,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: Color(0xFFDDE3E8),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: _textColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        value,
                        style: const TextStyle(
                          color: _headerColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                onTap == null ? Icons.lock_outline : Icons.chevron_right,
                color: Colors.black38,
                size: 20,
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
        title: const Text('إعادة ضبط الإعدادات'),
        content: const Text(
          'ستعود الوحدات وتنسيق الإحداثيات والسطوع إلى الإعدادات الافتراضية. لن تُحذف المواقع المحفوظة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إعادة الضبط'),
          ),
        ],
      ),
    );

    if (approved != true) return;
    await controller.reset();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تمت إعادة ضبط الإعدادات')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: _backgroundColor,
            appBar: AppBar(
              backgroundColor: _headerColor,
              title: const Text(
                'الإعدادات',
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
                const Padding(
                  padding: EdgeInsets.only(right: 4, bottom: 9),
                  child: Text(
                    'العرض والتنسيق',
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                _settingTile(
                  icon: Icons.language,
                  title: 'اللغة والأرقام',
                  value: 'العربية  •  123456789',
                  description: 'واجهة عربية مع أرقام غربية ثابتة',
                  onTap: null,
                ),
                const SizedBox(height: 10),
                _settingTile(
                  icon: Icons.straighten,
                  title: 'وحدات المسافة',
                  value: _distanceLabel(settings.distanceUnit),
                  description:
                      'أقل من 1 كم بالمتر؛ والمسافات الأطول بالوحدة المختارة',
                  onTap: () async {
                    final value = await _choose<DistanceUnit>(
                      context: context,
                      title: 'وحدة المسافة الطويلة',
                      selected: settings.distanceUnit,
                      options: DistanceUnit.values,
                      labelOf: _distanceLabel,
                    );
                    if (value != null) await controller.setDistanceUnit(value);
                  },
                ),
                const SizedBox(height: 10),
                _settingTile(
                  icon: Icons.my_location,
                  title: 'تنسيق الإحداثيات',
                  value: _coordinateLabel(settings.coordinateFormat),
                  description: 'تنسيق العرض فقط؛ لا يغيّر الإحداثيات المحفوظة',
                  onTap: () async {
                    final value = await _choose<CoordinateFormat>(
                      context: context,
                      title: 'تنسيق الإحداثيات',
                      selected: settings.coordinateFormat,
                      options: CoordinateFormat.values,
                      labelOf: _coordinateLabel,
                    );
                    if (value != null) {
                      await controller.setCoordinateFormat(value);
                    }
                  },
                ),
                const SizedBox(height: 18),
                const Padding(
                  padding: EdgeInsets.only(right: 4, bottom: 9),
                  child: Text(
                    'الشاشة',
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                _settingTile(
                  icon: Icons.wb_sunny_outlined,
                  title: 'سطوع الشاشة',
                  value: _brightnessLabel(settings.brightnessMode),
                  description: 'سطوع خاص بالتطبيق لتحسين الرؤية نهاراً',
                  onTap: () async {
                    final value = await _choose<BrightnessMode>(
                      context: context,
                      title: 'وضع السطوع',
                      selected: settings.brightnessMode,
                      options: BrightnessMode.values,
                      labelOf: _brightnessLabel,
                    );
                    if (value != null) {
                      await controller.setBrightnessMode(value);
                    }
                  },
                ),
                const SizedBox(height: 18),
                const Padding(
                  padding: EdgeInsets.only(right: 4, bottom: 9),
                  child: Text(
                    'النظام',
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                _settingTile(
                  icon: Icons.volume_up_outlined,
                  title: 'الصوت',
                  value: 'غير مفعّل حالياً',
                  description: 'لا توجد تنبيهات صوتية فعّالة في التطبيق حتى الآن',
                  onTap: null,
                ),
                const SizedBox(height: 10),
                _settingTile(
                  icon: Icons.restart_alt,
                  title: 'إعادة الضبط',
                  value: 'إرجاع الإعدادات الافتراضية',
                  description: 'لا يحذف المواقع أو البيانات المحفوظة',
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
