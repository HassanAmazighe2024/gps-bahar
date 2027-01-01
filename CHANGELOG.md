## 2027-01-01 — إصلاح مراجعة MapLibre وخرائط Offline
- تصحيح مستويات التكبير من `OfflineRegion.definition` وفق واجهة MapLibre 0.5.0، وإصلاح ملاحظات التنسيق التي أوقفت `flutter analyze`.
- حفظ كاميرا MapLibre بين الانتقال إلى البوصلة والعودة إلى الخريطة، مع استمرار معالجة أوامر الكاميرا المؤجلة.
- حساب حدود التنزيل من إطار العرض المرئي الفعلي بعد تحويل المنظور، وتحديثها بعد تحميل النمط وتحريك الكاميرا وتغيير الحجم.
- إضافة عرض صلاحية موارد Offline وتحديث المناطق المكتملة، مع معالجة دورة حياة اشتراك التنزيل وفشل تهيئة مدير Offline.
- تحديث اختبار الخريطة ليتعامل مع `MapLibreMap` بوصفه الجذر الحقيقي. CI للرأس الأخير لم يكتمل بعد، ولا يوجد ادعاء باختبار هاتف.

## 2027-01-01 — نقل الكاميرا وإضافة خرائط Seamap دون اتصال (فرع تجريبي)
- أصبح `MapLibreMap` جذر شاشة الخريطة ومالك الكاميرا والإيماءات؛ انتقلت أوامر تحريك الموقع والمسار المحفوظ إلى `MapController.moveCamera`.
- بقيت طبقات القارب وGOTO وWaypoints والمسارات عبر `FlutterMapAdapter` مؤقتاً، مع الحفاظ على callbacks وبيانات GPS Bahar.
- أضيفت `MapOfflineService` وصفحة «خرائط دون اتصال» لتنزيل المنطقة الظاهرة من Seamap وإدارة المناطق (تقدم/إيقاف/استكمال/حذف).
- التنزيل محدود بإطار لا يتجاوز 0.20° لكل بُعد، ومستويات تكبير 8–14، مع إبقاء الذاكرة المؤقتة التلقائية على إعداد MapLibre الأصلي.
- أُبقي cache القديم للتراجع فقط؛ لم يُحذف `flutter_map` لأن طبقات التراكب الحالية ما زالت تستخدم Adapter.
- كشف CI خطأ وصول إلى مستويات التكبير في OfflineRegion، ثم كشف ملاحظات تنسيق في التحليل؛ عولج الاثنان في الفرع. تشغيل الرأس الحالي ما زال قيد التنفيذ، ولم يُختبر على هاتف فعلي بعد.

## 2027-01-01 — بدء الجسر الانتقالي من FlutterMap إلى MapLibre (فرع تجريبي)
- ترقية `flutter_map` إلى 8.4.0 وإضافة `flutter_map_maplibre 0.2.0` و`maplibre 0.5.0`.
- استبدال خلفية OSM raster في MapPage بنمط Open Waters Seamap عبر `MapLibreLayer`، مع إبقاء FlutterMap مؤقتاً مسؤولاً عن الكاميرا والإيماءات.
- وضع طبقات القارب وGOTO وWaypoints والمسارات الحالية داخل `FlutterMapAdapter` للحفاظ على بياناتها وcallbacks أثناء الانتقال.
- استخدام إسناد المصدر الديناميكي `SourceAttribution` بدلاً من النص الثابت الخاص بـ OSM وحده.
- رفع minSdk في فرع التجربة إلى Android 7 / API 24، وهو تغيير توافق يجب مراجعته قبل الدمج.
- لم يُحذف flutter_map أو cache القديم، ولم تُنفذ تنزيلات Offline؛ التحقق من CI والجهاز الحقيقي مطلوب قبل الدمج أو ادعاء التكافؤ.

## 2027-01-01 — توحيد تنسيق إحداثيات نافذة MARK مع الإعدادات
- أصبحت حقول خط العرض والطول في نافذة MARK تعرض الصيغة المحددة في الإعدادات: الدرجات العشرية، أو الدرجات والدقائق العشرية، أو الدرجات والدقائق والثواني.
- أصبحت الحقول تقبل الصيغة المعروضة مع أحرف الاتجاه N/S/E/W، وتتحقق من نوع الاتجاه وحدود الدرجات والدقائق والثواني قبل الحفظ.
- الحفاظ على دقة إحداثيات GPS الأصلية عند الحفظ دون تغيير الحقول، حتى لا يؤدي تقريب العرض إلى تعديل الموقع.
- إضافة اختبارات لتحليل الصيغ الثلاث والإدخال العشري القديم والحالات غير الصحيحة.

## 2026-12-31 — إضافة منظور للخريطة الجغرافية الحقيقية
- تطبيق إمالة منظور 35 درجة على سطح الخريطة الجغرافي الحالي، مع الحفاظ على إحداثيات GPS الحقيقية للبلاطات والعلامات والوجهة والمسارات.
- إبقاء رموز MARK والقارب والوجهة ونهايات المسارات واضحة وغير مفلطحة عبر تعويض بصري محلي.
- الإبقاء على FlutterMap وTileLayer واحدة ومفتاح البلاطات ومصدر OpenStreetMap الحالي؛ لا يوجد تحميل موازٍ أو GPS subscription إضافي.
- الحفاظ على hit testing حتى تبقى إيماءات النقر والضغط المطول مرتبطة بالإحداثيات الجغرافية الصحيحة.
- إضافة اختبارات للمنظور وتعويض العلامات وثبات طبقة البلاطات أثناء تحديث GPS. لم يُقَس الأداء على هاتف فعلي بعد، والخريطة ما زالت تحتاج الإنترنت وليست خريطة بحرية رسمية أو Offline.

## 2026-12-31 — حفظ آخر رمز اختير في MARK
- تذكر آخر رمز اختاره المستخدم ليظهر تلقائياً عند فتح نافذة MARK التالية، مع إبقاء `markType` مستقلاً لكل موقع محفوظ.
- حفظ التفضيل ضمن إعدادات التطبيق المحلية والمتزامنة، مع دعم ملفات الإعدادات القديمة التي لا تحتوي على الحقل.
- إبقاء خريطة `FlutterMap` الحقيقية وطبقات البلاطات وGPS الحي وذاكرة تخزين العلامات كما هي؛ لم تُنقل خلفية الساحل التجريبية من نسخة DartPad الأخيرة.
- إضافة اختبارات لتوافق الإعدادات القديمة وحفظ رمز الموقع بعد إعادة تحميل البيانات.

## 2026-12-31 — إصلاح اختيار رموز المواقع وفتح تفاصيلها
- جعل رمز نافذة MARK تفاعلياً؛ يفتح منتقي العلامات البحرية ويعرض الاختيار قبل حفظ الموقع.
- حفظ نوع العلامة المختار مع بيانات waypoint باستخدام حقل markType الموجود دون تغيير صيغة JSON أو البيانات القديمة.
- توجيه الضغط على علامة الموقع في الخريطة إلى نافذة التفاصيل أولاً؛ يبقى تغيير الرمز متاحاً بالضغط على أيقونة نافذة التفاصيل.
- إضافة اختبارات لسلوك منتقي الرمز والضغط على علامة الموقع.


## 2026-12-31 — PERF-10: عزل وتخزين طبقات علامات الخريطة
- تخزين علامات المواقع المحفوظة مؤقتاً وإعادة بنائها فقط عند تغير قائمة المواقع.
- فصل علامات المواقع المحفوظة ونهايات المسارات عن طبقة القارب والوجهة الحية.
- الحفاظ على تفاعلات العلامات والتصميم وترتيب الطبقات وتدفق GPS دون تغيير.
## 2026-12-31 — Downloads backup responsiveness and visibility
- Add a visible folder marker so `Downloads/GPS Bahar` appears immediately after activation, even when the user has no saved data yet.
- Move Android folder creation and JSON snapshot copying to a dedicated single-thread executor, keeping large completed-track copies off the UI thread.
- Prevent repeated consent dialogs when multiple save callbacks arrive close together.

## 2026-12-31 — نسخة احتياطية اختيارية في Downloads
- إضافة موافقة داخل التطبيق لإنشاء مجلد `Download/GPS Bahar` وحفظ نسخ JSON من النقاط والمسارات المكتملة.
- استعمال MediaStore على Android 10+، وصلاحية التخزين القديمة فقط على Android 6–9.
- إبقاء سجل المسار الجاري في التخزين الخاص للتطبيق مع `flush: true`؛ لا تُضاف كتابة إلى Downloads لكل عينة GPS.
- ربط النسخ التلقائي عند حفظ waypoint أو إكمال track بخيار «تصدير» اليدوي في إدارة البيانات.
- أضيفت اختبارات وحدة لخدمة النسخ الاحتياطي. CI واختبار الهاتف الفعلي قيد الانتظار.

## 2026-12-31 — إزالة اعتماد حساس بوصلة غير مستخدم
- حذف `CompassService` غير المستخدم وإزالة حزمة `true_compass`؛ مصدر اتجاه البوصلة الفعلي هو GPS COG.
- تحديث توثيق البنية ليطابق تدفق التطبيق الحالي.

## 2026-12-31 — تنظيف الملفات الهيكلية غير المستخدمة
- حذف ستة ملفات Dart كانت تحتوي على تعليقات فقط ولا تقدم أي كود قابل للاستخدام.
- لم تتغير واجهة التطبيق أو وظائف GPS أو حفظ النقاط والمسارات أو المزامنة.

## 2026-12-31 — PERF-05: استعادة سجل المسار النشط والتحقق
- دُمج PR #31 في `main` على merge commit `feebea53b4261a627c2df354a6d8b931a016de15`.
- نجح GitHub Actions run `53001645582` في بناء Release APK وتشغيل `flutter analyze` واختبارات الوحدة ورفع artifact.
- لم تُجرَ قياسات Profile أو استعادة ملف طويل على هاتف فعلي؛ لا توجد أرقام أداء مثبتة.

## 2026-12-31 — PERF-05: استعادة سجل المسار النشط بالتدفق
- استبدال تحميل سجل JSONL النشط عبر `readAsLines()` بقارئ متدفق يحول الأسطر مباشرة إلى `TrackPoint` دون الاحتفاظ بنسخ النصوص وخرائط JSON الوسيطة.
- مشاركة قائمة النقاط المستعادة مع واجهة القراءة فقط بدلاً من نسخها مرة أخرى.
- الحفاظ على تجاهل السطر الأخير غير المكتمل فقط، مع رفض التلف في منتصف الملف.
- إضافة اختبارات للسطر النهائي المبتور وللسطر التالف في منتصف السجل.
- التحقق عبر GitHub Actions ما زال قيد الانتظار؛ لم تُجرَ قياسات استعادة ملف طويل أو ذاكرة على هاتف فعلي.

## 2026-12-31 — PERF-02: تحديث خطوط المسارات النشطة تدريجياً
- معالجة إعادة بناء هندسة المسار النشط بالكامل عند كل عينة GPS بسبب تغيّر هوية غلاف `Track`.
- إضافة `TrackPolylineCache` بمقاطع محدودة؛ تُحوّل النقاط الجديدة فقط وتُعاد الاستفادة من المقاطع المكتملة.
- الحفاظ على لون المسار وفصل الفجوات الزمنية البالغة دقيقتين، مع بقاء خط GOTO وعلامة القارب مستقلين.
- إضافة اختبارات للتحديث التدريجي وإعادة استخدام المقاطع والفجوات والإبطال والمسح.
- دُمج PR #30 في `main`؛ نجح GitHub Actions run `52998835682` في job `build`. لم يُجرَ اختبار هاتف أو قياس Profile، ولا ندّعي تحسناً رقمياً.

## 2026-12-31 — PERF-03: تقليل نسخ نقاط المسار
- أزيل نسخ قائمة تاريخ المسار كاملة عند كل عينة مقبولة؛ يضيف `TrackService` النقطة إلى مخزن داخلي واحد ويُنشئ غلاف `Track` جديداً دون نسخ القائمة.
- بقيت النقاط معروضة عبر `UnmodifiableListView` حتى لا تستطيع الواجهة تعديل بيانات التسجيل مباشرة.
- عند استعادة التسجيل النشط، يُعاد بناء المخزن الداخلي مرة واحدة من ملف JSONL.
- بقيت قواعد قبول GPS، وترتيب النقاط، والتوقيت، وكتابة JSONL مع `flush: true` كما هي.
- أضيف اختبار لثبات مرجع قائمة النقاط ومنع التعديل الخارجي. التحقق عبر CI والاختبار الميداني لم يُنجزا بعد.

## 2026-12-31 — PERF-01: عزل تحديثات GPS الحية
- فصل تحديث كل قراءة GPS عن إشعارات `HomeController` العامة؛ أصبحت قراءات الموقع الحية تحدّث `ValueListenable` مخصصاً، بينما تستمر تغييرات الحالة والأقمار في تحديث الواجهة.
- حصر إعادة البناء الناتجة عن قراءات GPS وإشعارات تسجيل المسار في محتوى الصفحة النشطة بدلاً من إعادة بناء `HomePage` و`Scaffold` بالكامل.
- تخزين هندسة خطوط المسارات المحفوظة/النشطة مؤقتاً وإعادة حسابها فقط عند تغير كائن المسار؛ يظل خط القارب إلى وجهة GOTO متجدداً مع كل قراءة GPS.
- إضافة اختبار لوصول تغييرات حالة الملاحة إلى notifier الحي مع استمرار إشعارات المتحكم العامة.
- لم تتغير دقة GPS أو إعدادات التدفق أو قواعد COG أو قبول عينات المسار أو التخزين أو التصميم.
- دُمج PR #28 في `main` على commit `85015d70a94dafc317ad4f83e29cfbaf96a41601`.
- نجح GitHub Actions run `52985188963` في بناء APK release و`flutter analyze` و`flutter test`.
- لم يُجرَ اختبار على هاتف Android فعلي أو قياس Profile؛ لا ندّعي تحسناً رقمياً في الأداء أو البطارية.

## 2026-12-31 — فصل main.dart واستخراج HomeController
- تقليص `main.dart` إلى تهيئة معالجات الأخطاء وتشغيل `GpsBaharApp`.
- نقل تهيئة MaterialApp واللغة والثيم إلى `lib/app/gps_bahar_app.dart`، ونقل شاشة HomePage إلى `lib/app/home_page.dart`.
- إنشاء `HomeController` لامتلاك تدفق GPS ودورة حياته وإعادة الاتصال وقراءات الموقع وCOG والأقمار وحساب المسافة والاتجاه إلى وجهة GOTO.
- الإبقاء على تصميم الصفحات ومعدل GPS والتخزين المحلي وخدمات النقاط والمسارات والمزامنة دون تغيير.
- إضافة اختبارات أولية لإدارة الوجهة عند غياب GPS.
- هذا فصل للكود وليس ادعاءً بتحسن مقاس في سرعة الرسم أو البطارية؛ نتيجة CI واختبار الهاتف ما زالا مطلوبين.

## 2026-12-31 — سجل تحسين الأداء وتنظيم المشروع (توثيق فقط)
- إضافة `PERFORMANCE_ROADMAP.md` لتسجيل ملاحظات الأداء والتنظيم مرتبة حسب الأولوية.
- توثيق متطلبات عزل تحديثات GPS، وتخزين خطوط المسارات مؤقتاً، وتحسين تسجيل/تحميل المسارات، وقياس الأداء على هاتف فعلي، وتحسين المزامنة.
- إضافة خطوات تنظيم تدريجي تفصل تهيئة التطبيق وحالة الملاحة والواجهات والتخزين المحلي عن المزامنة.
- إلزام تعليمات المشروع بتحديث حالة كل بند في سجل التحسينات بعد إصلاحه.
- لا تغيير في كود التطبيق أو إعدادات GPS أو التصميم؛ لا توجد قياسات أداء فعلية ضمن هذا التغيير.

## 2026-12-31 — تنفيذ الحساب الاختياري والمزامنة (يتطلب إعداد Firebase)
- إضافة تسجيل الدخول بحساب Google من أيقونة المستخدم فقط، مع زر مستقل لإضافة حساب آخر إلى Android حتى عند وجود حسابات محفوظة.
- إضافة مزامنة محلية-أولاً للنقاط ووجهة GOTO والمسارات المكتملة والإعدادات؛ التسجيل النشط وقراءات GPS الحية لا تُرفع.
- إضافة عزل بيانات Firestore حسب UID وقواعد أمان، وعلامات حذف للسجلات، وموافقة قبل نقل بيانات الجهاز إلى حساب مختلف.
- إضافة إعداد Firebase عبر GitHub Actions variables وتوقيع Android ثابت اختياري عبر secrets.
- الميزة السحابية غير مهيأة للتشغيل حتى يضيف المالك بيانات Firebase/OAuth وينشر قواعد Firestore ويختبرها على هاتف حقيقي.

## 2026-12-31 — متطلبات الحساب الاختياري والمزامنة (توثيق فقط)
- توثيق تجربة حساب Google الاختيارية من أيقونة المستخدم في شريط GPS، مع بقاء خيار «إضافة حساب Google آخر» ظاهراً حتى عند وجود حسابات على الهاتف.
- توثيق حدود البيانات المسموح بمزامنتها، والحفاظ على التخزين المحلي، وعزل بيانات المستخدمين عند تبديل الحسابات.
- لا يتضمن هذا التغيير تسجيل دخول أو مزامنة سحابية في الكود؛ التنفيذ يحتاج إعداد مشروع Firebase والتحقق من توافقه مع بيئة البناء الحالية.

## 2026-12-31 — توحيد الشريط العلوي وإظهار حالة GPS
- استبدال الشريط العلوي في البوصلة والخريطة بمكوّن GPS موحّد يحافظ على ألوان ومقاسات تصميم DartPad المرسل.
- ربط حلقات الدقة بقيمة الدقة الأفقية الفعلية من Position.accuracy بالمتر، مع إخفاء القراءة عند عدم توفرها.
- ربط أعمدة الإشارة بعدد أقمار GNSS المستخدمة فعلياً في التثبيت على Android عبر GnssStatus؛ لا تُعرض أرقام تجريبية.
- إضافة أيقونة حساب مؤقتة تمهيداً لربط الملف الشخصي لاحقاً، دون تنفيذ تسجيل دخول Gmail الآن.
- أضيفت خدمة Dart وجسر Android في خطوة إنشاء المشروع داخل GitHub Actions لأن مجلد Android يُولّد أثناء البناء.

## 2026-12-30 — تسجيل المسارات وحفظها وإدارتها
- إضافة خدمة TrackService ونموذجي Track/TrackPoint لتسجيل مسار GPS وحفظ كل عينة مقبولة وملف المسارات محلياً.
- حفظ التسجيل الجاري واستعادته كمسار غير مكتمل بعد إعادة تشغيل التطبيق.
- ربط زر الخريطة بتشغيل/إيقاف التسجيل وحفظ المسار باسم، مع اختيار اللون من ثمانية ألوان.
- إضافة سجل المسارات في إدارة البيانات، وعرض المسار المختار على الخريطة وحذفه.
- إضافة نوافذ معلومات عند النقر على المسار أو علامة waypoint، واختبارات لنموذج المسار والخدمة.
- لا يوجد تسجيل GPS مستمر في الخلفية عند تعليق التطبيق أو إغلاقه.

# Changelog — GPS Bahar

## 2026-12-30 — حفظ نمط البوصلة والخانات الأربع
- حفظ نمط البوصلة المختار (الأرقام، الحروف، بحري) ضمن `gps_bahar_settings.json`.
- حفظ اختيارات الخانات الأربع وترتيبها واستعادتها بعد التنقل وإعادة تشغيل التطبيق.
- توحيد قائمة خيارات الخانات والتحقق من القيم، مع دعم ملف الإعدادات القديم وإرجاع الافتراضي عند غياب الحقول الجديدة أو عدم صلاحيتها.
- إضافة اختبارات JSON واختبارات Widget لاختيار النمط وتغيير خانة واحدة.
- لم يتغير عدد خانات البوصلة أو تصميمها أو سلوك GPS وGOTO في تحديث حفظ النمط والخانات.


## 2026-12-30 — تفعيل اللغة الإنجليزية والتبديل بين اللغتين
- إضافة اختيار لغة حقيقي بين العربية والإنجليزية من صفحة الإعدادات، مع حفظ الاختيار ضمن ملف إعدادات التطبيق واستعادته عند التشغيل.
- ربط MaterialApp باللغة المختارة وتفعيل `supportedLocales` للعربية والإنجليزية فقط، مع العربية كلغة افتراضية.
- إضافة قاموس نصوص إنجليزي وربطه بالإعدادات واللوحة والقوائم والبوصلة والخريطة وصفحة المواقع ونوافذ حفظ/حذف المواقع.
- جعل اتجاه النص يتبع اللغة المختارة مع الحفاظ على صفوف الأزرار والتحكم بترتيب LTR والأرقام الغربية.
- إضافة اختبارات لتسلسل إعداد اللغة واختبارات Widget للترجمة والاتجاه والأرقام الغربية؛ نتيجة CI ما زالت قيد التحقق.

## 2026-12-30 — توحيد سياسة اللغات وقواعد الواجهة
- اعتماد العربية والإنجليزية فقط، والعربية هي اللغة الأساسية؛ لا تُضاف لغة أخرى دون موافقة المالك.
- تثبيت RTL للنص العربي وLTR للنص الإنجليزي، مع بقاء ترتيب عناصر التحكم LTR في اللغتين.
- تثبيت الأرقام الغربية `0–9` والقيم التقنية والإحداثيات LTR عند الحاجة.
- توثيق حماية الهوية البصرية ومنع أي تغيير في التصميم بسبب الترجمة.
- إضافة معايير قبول لاختبار الترجمة والاتجاهات وعدم اختلاق بيانات GPS أو المستشعرات.

## 2026-12-30 — قواعد الهوية البصرية والاتجاهات متعددة اللغات
- توثيق إلزامي لحماية الهوية البصرية القائمة وعدم تغيير الألوان والخطوط والأحجام والمسافات والتخطيط والتنقل دون موافقة صريحة من المالك.
- توضيح الفصل بين اتجاه النص العربي RTL وترتيب عناصر التحكم LTR على مستوى المكونات، مع إبقاء الأرقام الغربية `0–9` في العربية والإنجليزية فقط.
- التأكيد على عدم تعميم اتجاه واحد على التطبيق وعدم اختلاق أي بيانات GPS أو أقمار صناعية أو دقة أو اتجاه غير متوفرة من مصدر حقيقي.
- توثيق ضرورة إضافة اختبارات واجهة مركزة للتحقق من اتجاه النص وترتيب عناصر التحكم.

## 2026-12-29 — إعدادات الوحدات والإحداثيات والسطوع (قيد التحقق على فرع)
- إضافة خيارين لعرض المسافة: `km` أو `NM / Cable`، مع إبقاء بيانات الحساب الداخلية بالمتر.
- إضافة ثلاثة تنسيقات للإحداثيات مع اعتماد `DD° MM.MMM′` افتراضياً والأرقام الغربية.
- إضافة أوضاع سطوع خاصة بنافذة التطبيق وحفظ التفضيلات محلياً.
- ربط الإعدادات بالبوصلة والخريطة وقائمة المواقع ونافذة MARK، مع إبقاء إعادة الضبط منفصلة عن بيانات المواقع.
- التنفيذ موجود على `feature/settings-units-localization-brightness` ولم يُدمج بعد في `main`؛ الترجمة الإنجليزية والتبديل الفعلي بين اللغتين والاختبار الميداني لم تُنفّذ بعد.

## 2026-12-29

### عرض اسم وجهة GOTO في البوصلة
- عرض اسم أو رقم الموقع المختار كوجهة GOTO وحده داخل الشريط البيضاوي بين الخانات الأربع وقرص البوصلة.
- إعادة الخانات الأربع إلى إعدادها السابق وإزالة «الهدف» من قائمة اختيار المعلومات؛ يظهر — عند عدم اختيار وجهة.

### تحديث تصميم صفحة المواقع
- استبدال قائمة GOTO القديمة بتصميم صفحة المواقع المستلهم من DartPad، مع الحفاظ على ألوان الصفحة وبطاقاتها.
- إضافة البحث في أسماء المواقع وملاحظاتها، والترتيب حسب الأقرب أو الاسم تصاعدياً/تنازلياً أو الأحدث.
- إظهار المسافة والاتجاه المستقيم من آخر موقع GPS صالح؛ تظهر — عندما لا تتوفر قراءة GPS.
- الإبقاء على اختيار وجهة GOTO واحدة وحذف المواقع مع تأكيد الحذف.
- تمرير موقع GPS الحالي إلى الصفحة عبر ValueNotifier لتحديث المسافة والاتجاه دون إنشاء مصدر GPS ثانٍ.
- إضافة اختبارات Widget للعرض والترتيب والبحث وحالة غياب GPS.
- تصحيح تنسيق المسافة بإزالة تهريب علامة `$` حتى تظهر القيمة المحسوبة فعلياً.
- تصحيح اختبار البحث ليفحص اسم الموقع داخل بطاقته، واختبار GPS للتحقق من المسافة والاتجاه بعد وصول القراءة.
- لم تُضف حزم جديدة. التحقق عبر GitHub Actions مطلوب قبل الدمج؛ لا يُدّعى إجراء اختبار على هاتف فعلي ضمن هذا التغيير.


## 2026-12-29

### بوصلة الهاتف بالشمال الحقيقي وتوجيه GOTO
- إضافة حساس اتجاه الهاتف على Android مع تصحيح الانحراف المغناطيسي بنموذج WMM2025.
- إبقاء GPS COG منفصلاً عن اتجاه الهاتف واستخدامه كخيار احتياطي عند غياب الحساس.
- توجيه المثلث الحالي نحو الوجهة المحفوظة المختارة في GOTO دون تغيير تصميمه.
- تحديث bearing عند تغيير الوجهة أو موقع GPS، وإيقاف الحساس عند مغادرة شاشة البوصلة.
- استخدام حزمة `true_compass: ^0.0.3` التي توفر WMM2025 محلياً مع تعويض دوران الشاشة وميل الهاتف؛ أضيفت اختبارات حسابية، وفحوص CI واختبار الهاتف الفعلي مطلوبان قبل الدمج.

## 2026-12-28

### تشغيل الفحوصات على طلبات الدمج
- إضافة حدث `pull_request` للطلبات الموجهة إلى `main` حتى ينفذ GitHub Actions بناء APK والتحليل والاختبارات قبل الدمج.

### تنسيق نافذة MARK وحفظ تفاصيل النقطة
- مطابقة شكل نافذة MARK مع التصميم المرسل: Dialog أبيض بزوايا 24، أيقونة دائرية، حقول رمادية، زران، وزر إغلاق علوي.
- عرض إحداثيات الموقع والتاريخ والوقت الفعليين عند فتح نافذة الحفظ.
- حفظ الملاحظة وتاريخ ووقت التسجيل داخل بيانات النقطة، مع الإبقاء على قراءة النقاط القديمة التي لا تحتوي هذين الحقلين.
- زر «الذهاب إلى» يحفظ النقطة ويعيّنها وجهة GOTO، بينما ENTER يحفظها دون تغيير الوجهة.

### حفظ المواقع وGOTO والتنقل بين الصفحات
- جعل زر MARK يفتح نافذة تسمية تعرض إحداثيات موقع GPS ثم يحفظه محلياً.
- الضغط المطوّل على الخريطة يفتح نافذة الحفظ نفسها لإحداثيات الموضع المضغوط؛ النقرة العادية لم تعد تغيّر الوجهة.
- تنفيذ صفحة GOTO لعرض المواقع المسماة، تعيين وجهة واحدة، وحذف موقع.
- حفظ قائمة المواقع ومعرّف الوجهة المختارة في ملف JSON داخل مجلد مستندات التطبيق باستخدام path_provider.
- إضافة السحب الأفقي للتنقل بين البوصلة والخريطة، مع تخصيص حواف الخريطة لتفادي التعارض مع السحب والتكبير المعتاد.
- إضافة أوصاف موجزة لعناصر القوائم العامة وصفحات التفاصيل، مع توضيح ما لم يُفعّل بعد.
- أُضيفت اختبارات لوحدة Waypoint للتحويل من/إلى JSON والتحقق من الإحداثيات والاسم.

### فصل واجهة Geolocator في خدمة GPS
- نقل استدعاءات فحص وطلب الأذونات، والتحقق من تفعيل خدمة الموقع، وفتح إعدادات الهاتف، وبدء تدفق الموقع، وحساب المسافة إلى `lib/services/gps_service.dart`.
- بقيت HomePage مالكة لاشتراك الموقع ودورة حياة التطبيق وحالة GPS المعروضة؛ لم يتغير أسلوب إعادة التشغيل أو إلغاء الاشتراك.
- لا تغيير في صفحات الواجهة أو التخطيط أو الخطوط أو الألوان أو الأحجام أو الأزرار أو الحزم.
- أُضيف اختبار وحدة لحساب المسافة بين إحداثيات متطابقة؛ يلزم تشغيله ضمن GitHub Actions قبل الدمج.


### فصل حسابات الوقت والملاحة عن HomePage
- نقل تنسيق ساعة الهاتف ومدة الرحلة ووقت الوصول إلى `lib/utils/navigation_utils.dart` كدوال مستقلة لا تعتمد على Widgets أو حالة التطبيق.
- بقيت HomePage مالكة لحالة GPS والوجهة والسرعة والمسافة، وتستدعي الدوال مع القيم الحالية.
- حافظنا على معنى «الوقت» في البوصلة كساعة الهاتف، وعلى معناه في الخريطة كمدة الرحلة المتبقية.
- أضفنا اختبارات وحدات لهذه الحسابات، وأضفنا `flutter test` إلى GitHub Actions.
- لم تتغير صفحات الواجهة أو الألوان أو الخطوط أو الأحجام أو المسافات أو ترتيب العناصر.


### استعادة قائمة اختيار المعلومات الثمانية في البوصلة
- الإبقاء على ثمانية خيارات منفصلة، مع «الوقت» و«وقت الوصول» كخيارين مستقلين.
- إضافة الأيقونة المحددة لكل خيار، بما فيها `Icons.access_time` للوقت و`Icons.schedule` لوقت الوصول.
- مطابقة الخط مع كود DartPad: 16px، وزن w800، letterSpacing -0.5، وارتفاع 0.9؛ وعنوان النافذة 19px بوزن w900.
- استعادة تصميم اللوحة الأصلي: RTL، زوايا اللوحة 24، زوايا الخيارات 14، وعمودان بنسبة 3.4.


### استعادة خيار الساعة وأيقونات وقالب قائمة البوصلة
- إعادة خيار «الوقت» إلى القائمة كخيار مستقل عن «وقت الوصول»، مع أيقونة `Icons.access_time`، بينما يستخدم «وقت الوصول» أيقونة `Icons.schedule`.
- إعادة الأيقونات الخاصة بكل خيار كما في كود DartPad المرسل.
- مطابقة تنسيق القائمة: شبكة بعمودين، حاوية بيضاء بزوايا 24، والخيارات بخط 16 ووزن w800 وتباعد أحرف -0.5 وارتفاع 0.9.
- عرض «الوقت» من ساعة الهاتف المحلية، وتحديثها مع «وقت الوصول» كل 30 ثانية أثناء ظهور البوصلة.


### تحسين خانات البوصلة والموقع ووقت الوصول
- جعل قائمة «اختر المعلومة» شبكة صغيرة بعمودين في كل صف.
- دمج خط العرض والطول في خيار واحد باسم «الموقع»، وعرضهما بصيغة الدرجات والدقائق العشرية مع N/S/E/W.
- جعل «الموقع» و«وقت الوصول» ضمن الخانات الافتراضية للبوصلة.
- حساب وقت الوصول من ساعة الهاتف المحلية (`DateTime.now()`) مضافاً إليها مدة الوصول المقدرة من المسافة والسرعة؛ لا يعتمد على طابع وقت GPS.
- تحديث قيمة وقت الوصول كل 30 ثانية ما دامت البوصلة ظاهرة والخانة مختارة.


### إزالة آخر ملاحظات flutter analyze
- استبدال استدعاءات `withOpacity` الأربعة في البوصلة والخريطة بـ `withValues(alpha: ...)` مع الحفاظ على نسب الشفافية نفسها.
- لم يتغير شكل الألوان أو التخطيط أو سلوك الأزرار.


### إصلاح إعداد flutter analyze في GitHub Actions
- إضافة اعتماد التطوير `flutter_lints` الذي يشير إليه ملف `analysis_options.yaml` الذي ينشئه `flutter create` أثناء CI.
- حذف اختبار Flutter الافتراضي الذي ينشئه `flutter create` عندما يستهدف `MyApp`، لأنه لا يطابق نقطة الدخول `GpsBaharApp` ولا يوجد حالياً اختبار مخصص محفوظ في المستودع.
- إزالة `_chooseField` وقائمة `_options` غير المستخدمتين من `main.dart`؛ اختيار خانات البوصلة ما زال يتم داخل شاشة البوصلة نفسها.


### تبسيط MENU وإضافة GOTO
- جعل زر MENU يفتح لوحة الواجهة العامة مباشرة، دون القائمة الوسيطة أو خياراتها القديمة.
- استبدال ENTER بـ GOTO في شاشتي البوصلة والخريطة.
- إضافة صفحة GOTO مستقلة كهيكل فارغ جاهز لإضافة المواقع لاحقاً؛ لم تُنفذ إدارة المواقع أو حفظها بعد.
- إزالة نافذة معلومات GPS التي كان يفتحها ENTER، وإزالة إجراءات نقطة البداية واختيار الوجهة التي كانت متاحة حصراً من قائمة MENU القديمة.
- الإبقاء على PAGE وMARK وتصميم البوصلة والخريطة، مع استمرار تحديد الوجهة بالنقر على الخريطة.

### إضافة الواجهة العامة للتطبيق
- إضافة لوحة عامة من ست بطاقات بنفس الألوان والترتيب والأبعاد الواردة في تصميم المستخدم.
- إضافة مدخل إلى اللوحة من زر MENU في شاشتي البوصلة والخريطة.
- ربط بطاقتي البوصلة والخريطة بالشاشتين الفعليتين مع إبقاء حالة GPS والوجهة والنقاط في HomePage.
- فصل صفحات الإعدادات والبيانات والتقويم ومعلومات النظام، مع مكونات مشتركة للقوائم والتفاصيل.
- صفحات القوائم والتفاصيل الداخلية هي حالياً هيكل تنقل أولي؛ لم تُنفذ بعد وظائف الإعدادات أو استيراد/تصدير البيانات أو حسابات التقويم البحري.
- لم تتغير الحزم أو إعدادات Android أو تصميم البوصلة والخريطة.

This file records meaningful repository changes in reverse chronological order. Keep entries concise and factual. Do not list planned work as completed work.

## 2026-12-24

### تأكيد حل الشاشة السوداء بتعطيل Impeller
- وثّقنا أن المستخدم أكد اختفاء العَرَض على جهازه بعد تعطيل Impeller في Android.
- تحققنا من أن `.github/workflows/build.yml` يضيف `io.flutter.embedding.android.EnableImpeller=false` إلى Manifest الذي يُولّد أثناء CI.
- أضفنا تقرير `ANDROID_RENDERING_FIX.md` وربطناه من README وARCHITECTURE وDEVELOPMENT_HISTORY.
- توثيق فقط: لم يتغير كود Dart أو تصميم الواجهة أو حزم المشروع، ولا ندعي أن هذا التحديث التوثيقي أجرى بناء APK أو اختبار جهاز جديد.


### تشخيص مؤقت لرسم البوصلة
- أزيل رسم `CompassPainter` و`CustomPaint` مؤقتًا من مساحة البوصلة، مع إبقاء بقية واجهة التطبيق وسلوك أزرار التنقل دون تغيير.
- هذا تغيير تشخيصي وليس حالة نهائية للواجهة؛ يجب إعادة رسم البوصلة بعد تحديد السبب.
- نتيجة الاختبار على الهاتف: المساحة السوداء ما زالت ظاهرة بعد حذف رسم البوصلة؛ لذلك لم يعد `CompassPainter` أو `CustomPaint` مرشحًا لسبب المشكلة.

### متابعة إعادة رسم شاشة البوصلة
- عند استئناف التطبيق، أعد إنشاء شجرة شاشة البوصلة كاملة بدلاً من طبقة رسم القرص فقط، مع إبقاء حالة GPS والوجهات والنقاط في `HomePage`.
- عند resume، ينتظر تدفق الإعادة بدء إلغاء الاشتراك القديم قبل بدء GPS جديد، وأخطاء الاشتراك القديم لا تغير حالة الواجهة بعد الإلغاء.
- يلزم تثبيت APK وتجربة الرجوع من الخريطة والخلفية على الهاتف؛ لا يزال سبب المساحة السوداء غير مؤكد دون سجل الجهاز.

### Follow-up fixes: GPS permission and responsive layout
- Request foreground location permission before checking whether the device location service is enabled; show a clear GPS status and provide a tap path to Android app/location settings.
- Add ACCESS_COARSE_LOCATION and ACCESS_FINE_LOCATION to the generated Android manifest during CI, after `flutter create` regenerates the Android project.
- Use LayoutBuilder-derived dimensions, Flexible/FittedBox, and a size-constrained compass dial so the four data boxes and controls adapt to available height while preserving the approved visual structure.
- CI build, static analysis, and on-device rendering verification remain pending.

### Bug fixes
- Build only the active Compass or Map page instead of keeping both page trees in an `IndexedStack`.
- Recreate the map controller when opening the map.
- Retain and cancel the GPS position-stream subscription with the page lifecycle, retry GPS initialization on app resume when no subscription is active, and validate coordinates before applying them.
- Preserve the existing visual layout and compass drawing. On-device confirmation of the reported black rendering area is still pending.

### Agent Skills
- Added eight selected upstream Flutter and Dart Agent Skills under `.agents/skills/`.
- Added an index with upstream sources, intended use, and compatibility cautions.
- Updated `AGENTS.md` and `README.md` to explain how coding agents should consult the skills.
- No Dart source, UI, GPS behavior, package dependencies, or build workflow was changed.

### Documentation
- Added `AGENTS.md` with mandatory project-specific instructions for AI coding agents and contributors.
- Added `DEVELOPMENT_RULES.md` with the required inspection, implementation, debugging, and verification workflow.
- Added `ARCHITECTURE.md` describing the verified current code, data flow, CI build process, limitations, and the separate approved target design.
- Added this `CHANGELOG.md`.
- Updated `README.md` to link the project documentation.

### Scope and verification
- Documentation-only change. No Dart source, UI, GPS behavior, dependencies, or build workflow were changed.
- No Flutter analysis, tests, APK build, or on-device test was run as part of this documentation update.


### Navigation and rendering diagnostics — 2026-12-24
- Add destination selection from map taps and saved points; calculate distance and ETA to the selected destination.
- Keep GPS COG as movement direction and draw the active destination leg.
- Stop/restart the GPS stream across app lifecycle transitions and rebuild the compass paint subtree after resume.
- Log Flutter framework and platform errors for logcat diagnosis. Black-screen root cause remains unconfirmed pending device logs and on-device testing.


### GPS lifecycle and map identity — 2026-12-24
- Guard asynchronous GPS startup with an app-lifecycle generation so a permission/service check started before pause cannot attach a stale stream after the app becomes inactive.
- Retry GPS startup after an in-flight startup is invalidated by a pause/resume transition; clear the retained subscription reference when the stream errors or completes so the user can retry. Failed position streams now cancel on error to prevent an errored listener from remaining active while a replacement is started.
- Set the OpenStreetMap tile User-Agent package identifier to the actual Android application ID generated by CI (`com.bahar.gps.gps_bahar`).
- The black-screen root cause remains unconfirmed. No Flutter analyzer, widget test, or on-device rendering check is claimed by this change.

## 2026-12-30
- Use GPS Course Over Ground (COG) as the compass's only heading source; remove phone compass-sensor input from the app flow.
- Keep the last valid moving COG through stops and short GPS heading gaps.
- Removed the horizontal heading tape at the owner's request; the original compass face remains the direction display.
- Replaced fixed per-frame heading interpolation with time-based easing so the compass follows the latest GPS COG much faster without abrupt jumps.
- Request more responsive GPS updates (zero distance filter and a one-second Android interval where supported), with automatic retry after unexpected stream interruption.


## 2026-12-30 — Destination bearing compass field
- Replaced the unused Depth compass-field option with Target bearing (الوجهة) and a navigation icon.
- Display the GPS bearing from the current position to the selected GOTO destination in degrees, and rotate the field arrow to that bearing.
- Show an unavailable placeholder when there is no current GPS position, selected destination, or valid bearing.


## 2026-12-31 — Incremental active-track map rendering
- Corrected an active-recording cache gap: the active Track wrapper changes for each accepted GPS sample, so the earlier identity-based cache rebuilt the full active track geometry repeatedly.
- Added a chunked incremental TrackPolylineCache that converts only newly appended points and preserves completed polyline chunks.
- Kept saved-track rendering, time-gap segmentation, track colors, GPS sampling, JSONL persistence, and flush behavior unchanged.
- Added unit tests for incremental updates, chunk reuse, time gaps, cache invalidation, and clearing.
- This change is under review in PR #30. CI and real-device profiling are pending; no measured performance gain is claimed.


## 2026-12-31 — Downloads backup status
- إصلاح رسالة التصدير اليدوي: لا يعرض التطبيق نجاح تحديث النسخة الاحتياطية إذا فشل أحد ملفات التصدير؛ يعرض رسالة فشل واضحة بدلاً من ذلك.


## 2026-12-31 — Compass dial animation isolation
- نقلت مؤقّت الدوران وحالة الزوايا إلى مكوّن قرص البوصلة الداخلي، حتى لا تعيد إطارات الحركة بناء خانات المعلومات أو أزرار الشاشة أو شريط GPS.
- حافظت على خوارزمية التنعيم ومراقبة دورة حياة التطبيق وقراءة COG والهدف كما هي.
- أضفت اختباراً يراقب بقاء صف الأزرار دون إعادة بناء أثناء إطار حركة القرص.
- التحقق عبر CI وقياس الجهاز الفعلي مطلوبان؛ لا توجد نتيجة أداء رقمية بعد.


## 2026-12-31 — Live map update isolation
- فصلت تحديثات GPS عن إعادة بناء صفحة الخريطة كاملة؛ أصبحت طبقات القارب والوجهة وخطوط الملاحة وبيانات الشريط والخانات تتحدث داخل أجزاء مستقلة.
- بقيت FlutterMap وطبقة البلاطات وعلامات المواقع المحفوظة مستقرة أثناء التحديثات الحية.
- أضفت اختبار Widget يتحقق من تحديث علامة القارب دون إعادة إنشاء عناصر الخريطة الثابتة.
- لم تتغير إعدادات GPS أو COG أو تسجيل المسارات وحفظها؛ يلزم نجاح CI وقياس الجهاز الفعلي.


## 2026-12-31 — Persistent cache for viewed map tiles

- Added app-private persistent caching for tiles requested through the existing visible OpenStreetMap TileLayer. Viewed areas can be reopened from local cache after normal app restarts and can remain available on a network failure when cached.
- The cache honours HTTP freshness and validator headers; no custom no-cache request or stale-retention override was introduced. No map-area prefetch, bulk download, or offline-region feature is included.
- Added always-visible OpenStreetMap contributor attribution with a link to the copyright/licence page.
- Kept the existing FlutterMap, TileLayer, HTTPS tile URL, MapController, GPS source, and map overlays. Cache initialization is shared; storage failure falls back to the normal network provider.
- Added service and widget coverage. CI and real-device testing remain pending.

## 2027-01-01 — Documentation only: MapLibre / Open Waters plan

- Added `MAPLIBRE_MIGRATION_PLAN.md` with the phased, map-layer-only migration strategy, preserved-function checklist, toolchain gate, marine-data review, licensing/attribution requirements, offline strategy, and acceptance tests.
- Linked the plan from contributor/agent instructions and architecture/history documentation.
- No application source, dependency, map engine, cache, or runtime behavior changed. `flutter_map` remains the active map engine.
