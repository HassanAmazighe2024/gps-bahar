import 'package:material_ui/material_ui.dart';

import '../utils/app_text.dart';

/// Clear, factual information for each secondary menu entry.
class MenuDetailPage extends StatelessWidget {
  const MenuDetailPage({
    super.key,
    required this.title,
  });

  final String title;

  static const Map<String, _MenuInfo> _details = {
    'اللغة': _MenuInfo(
      icon: Icons.language,
      summary: 'اختر العربية أو الإنجليزية من الإعدادات.',
      description: 'واجهة GPS Bahar تدعم العربية والإنجليزية. يمكن اختيار اللغة من الإعدادات.',
      status: 'قيد التطوير',
    ),
    'الوحدات': _MenuInfo(
      icon: Icons.straighten,
      summary: 'وحدات العرض قابلة للاختيار من الإعدادات.',
      description: 'تُعرض السرعة بالعقدة (kn)، ويمكن اختيار وحدة المسافة بين km أو NM أو mi.',
      status: 'موجود',
    ),
    'السطوع': _MenuInfo(
      icon: Icons.brightness_6_outlined,
      summary: 'سطوع نافذة التطبيق قابل للضبط.',
      description: 'يمكن ضبط سطوع نافذة التطبيق من إعدادات GPS Bahar دون تغيير سطوع نظام الهاتف.',
      status: 'غير مفعّل',
    ),
    'الصوت': _MenuInfo(
      icon: Icons.volume_up_outlined,
      summary: 'لا توجد تنبيهات صوتية حالياً.',
      description: 'لم تتم إضافة أصوات أو تنبيهات صوتية إلى التطبيق بعد.',
      status: 'غير مفعّل',
    ),
    'إعادة الضبط': _MenuInfo(
      icon: Icons.restart_alt,
      summary: 'لا توجد عملية مسح شامل مفعّلة.',
      description: 'هذه الصفحة معلومات فقط حالياً. لن تُحذف المواقع المحفوظة من هنا، ولا توجد إعادة ضبط شاملة مفعّلة.',
      status: 'غير مفعّل',
    ),
    'النقاط المحفوظة': _MenuInfo(
      icon: Icons.location_on_outlined,
      summary: 'مواقع الصيد التي حفظتها بزر MARK.',
      description: 'تظهر هنا معلومات عن نقاط الصيد. افتح صفحة GOTO لعرض المواقع المسماة، وتعيين أي موقع منها كوجهة، أو حذفه.',
      status: 'موجود',
    ),
    'المسارات': _MenuInfo(
      icon: Icons.timeline,
      summary: 'سجل المسارات المسجلة وحفظها وعرضها على الخريطة.',
      description: 'سجّل حركة القارب من GPS، وأوقف التسجيل لحفظ المسار باسم تختاره. يمكنك فتح المسار على الخريطة أو حذفه من السجل.',
      status: 'موجود',
    ),
    'استيراد': _MenuInfo(
      icon: Icons.file_open_outlined,
      summary: 'إضافة مواقع من ملف خارجي.',
      description: 'استيراد ملفات GPX أو CSV غير متاح حالياً. لم يتم ربط التطبيق بعد بواجهة اختيار الملفات أو التحقق من بياناتها.',
      status: 'غير مفعّل',
    ),
    'تصدير': _MenuInfo(
      icon: Icons.ios_share,
      summary: 'إخراج نسخة من المواقع إلى ملف.',
      description: 'تصدير المواقع إلى GPX أو CSV غير متاح حالياً. احتفظ بنسخة احتياطية منفصلة من المواقع المهمة إلى أن تُضاف هذه الوظيفة.',
      status: 'غير مفعّل',
    ),
    'حذف الكل': _MenuInfo(
      icon: Icons.delete_sweep_outlined,
      summary: 'إدارة حذف البيانات المحفوظة.',
      description: 'الحذف الشامل غير مفعّل حالياً. يمكن حذف كل نقطة بشكل منفصل من صفحة GOTO.',
      status: 'غير مفعّل',
    ),
    'المد والجزر': _MenuInfo(
      icon: Icons.waves,
      summary: 'يتطلب بيانات موثوقة لمحطة المد والجزر.',
      description: 'لا يعرض التطبيق حالياً أوقات المد والجزر أو ارتفاع المياه؛ لم يتم ربطه بمحطة قياس أو مصدر بيانات موثوق.',
      status: 'لا توجد بيانات',
    ),
    'شروق الشمس': _MenuInfo(
      icon: Icons.wb_sunny_outlined,
      summary: 'وقت الشروق حسب موقع القارب.',
      description: 'حساب وعرض وقت الشروق حسب إحداثيات GPS وتاريخ الهاتف غير مفعّل في النسخة الحالية.',
      status: 'قيد التطوير',
    ),
    'غروب الشمس': _MenuInfo(
      icon: Icons.nights_stay_outlined,
      summary: 'وقت الغروب حسب موقع القارب.',
      description: 'حساب وعرض وقت الغروب حسب إحداثيات GPS وتاريخ الهاتف غير مفعّل في النسخة الحالية.',
      status: 'قيد التطوير',
    ),
    'القمر': _MenuInfo(
      icon: Icons.dark_mode_outlined,
      summary: 'معلومات طور القمر.',
      description: 'لا توجد حالياً بيانات محسوبة أو معروضة عن طور القمر أو إضاءته.',
      status: 'لا توجد بيانات',
    ),
    'التقويم': _MenuInfo(
      icon: Icons.calendar_month_outlined,
      summary: 'التقويم البحري غير مفعّل حالياً.',
      description: 'لا تعرض الصفحة حالياً تاريخ اليوم أو تقويماً بحرياً فعلياً. لم تتم إضافة حسابات المد والجزر أو أطوار القمر بعد.',
      status: 'غير مفعّل',
    ),
    'الإصدار': _MenuInfo(
      icon: Icons.info_outline,
      summary: 'GPS Bahar 1.0.0.',
      description: 'رقم الإصدار المعرّف حالياً في المشروع هو 1.0.0. سيظهر رقم الإصدار الجديد عند تحديث تعريف التطبيق.',
      status: 'موجود',
    ),
    'الجهاز': _MenuInfo(
      icon: Icons.phone_android,
      summary: 'معلومات طراز الهاتف غير معروضة بعد.',
      description: 'قراءة اسم الشركة والطراز من الهاتف لم تُربط بعد بصفحة معلومات النظام.',
      status: 'غير مفعّل',
    ),
    'النظام': _MenuInfo(
      icon: Icons.android,
      summary: 'معلومات نظام التشغيل غير معروضة بعد.',
      description: 'لا تعرض هذه الصفحة حالياً إصدار Android أو تفاصيل النظام تلقائياً.',
      status: 'غير مفعّل',
    ),
    'الترخيص': _MenuInfo(
      icon: Icons.verified_outlined,
      summary: 'الخريطة تعتمد على بلاطات OpenStreetMap عبر الإنترنت.',
      description: 'الخريطة الحالية مبنية على بلاطات OpenStreetMap عبر الإنترنت، وليست خريطة بحرية رسمية أو خريطة Offline. يجب مراعاة شروط نسبة البيانات والترخيص عند إعادة الاستخدام.',
      status: 'معلومات',
    ),
    'الدعم': _MenuInfo(
      icon: Icons.support_agent,
      summary: 'قناة الدعم لم تُحدّد داخل التطبيق.',
      description: 'لا توجد حالياً صفحة اتصال أو قناة دعم مدمجة. يمكن إرسال ملاحظات التطوير عبر مستودع GPS Bahar على GitHub.',
      status: 'معلومات',
    ),
  };

  static String summaryFor(String title) =>
      _details[title]?.summary ?? 'معلومات هذا الخيار.';

  @override
  Widget build(BuildContext context) {
    final info = _details[title] ??
        const _MenuInfo(
          icon: Icons.info_outline,
          summary: 'معلومات هذا الخيار.',
          description: 'لا توجد تفاصيل إضافية مسجلة لهذا العنصر حالياً.',
          status: 'معلومات',
        );

    return Directionality(
      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F2F2),
        appBar: AppBar(
          backgroundColor: const Color(0xFF7A8A99),
          title: Text(
            AppText.of(context, title),
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
              height: 0.9,
              color: Colors.white,
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Color(0xFFDDE3E8),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        info.icon,
                        size: 27,
                        color: Color(0xFF2F3A44),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        AppText.of(context, info.summary),
                        textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2F3A44),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    AppText.of(context, info.status),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF53616C),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppText.of(context, info.description),
                  textAlign: Localizations.localeOf(context).languageCode == 'ar' ? TextAlign.right : TextAlign.left,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.7,
                    color: Color(0xFF3F474D),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuInfo {
  const _MenuInfo({
    required this.icon,
    required this.summary,
    required this.description,
    required this.status,
  });

  final IconData icon;
  final String summary;
  final String description;
  final String status;
}
