import 'package:material_ui/material_ui.dart';

import '../services/account_sync_controller.dart';
import '../services/cloud_sync_service.dart';
import '../utils/app_text.dart';

Future<void> showAccountSheet(
  BuildContext context,
  AccountSyncController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AccountSheet(controller: controller),
  );
}

class _AccountSheet extends StatelessWidget {
  const _AccountSheet({required this.controller});

  final AccountSyncController controller;

  Future<void> _signIn(BuildContext context, {bool chooseAnother = false}) async {
    try {
      await controller.signInWithGoogle(
        chooseAnotherAccount: chooseAnother,
      );
    } on FirebaseConfigurationMissingException {
      if (context.mounted) {
        _showMessage(context, 'خدمة الحساب غير مهيأة بعد');
      }
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, controller.statusKey ?? 'تعذّر تسجيل الدخول بحساب Google');
      }
    }
  }

  Future<void> _addAccount(BuildContext context) async {
    try {
      await controller.addGoogleAccountToDevice();
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, controller.statusKey ?? 'تعذّر فتح إضافة حساب Google');
      }
    }
  }

  Future<void> _sync(BuildContext context) async {
    try {
      await controller.syncNow();
    } on AccountDataOwnershipException {
      if (!context.mounted) return;
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppText.of(dialogContext, 'بيانات الهاتف مرتبطة بحساب آخر')),
          content: Text(
            AppText.of(
              dialogContext,
              'توجد بيانات محلية سبق ربطها بحساب مختلف. هل تريد دمج بيانات هذا الهاتف مع الحساب الحالي؟ سيبقى النسخ الموجود في الحساب السابق محفوظاً.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppText.of(dialogContext, 'إلغاء')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(AppText.of(dialogContext, 'دمج ومزامنة')),
            ),
          ],
        ),
      );
      if (approved == true && context.mounted) {
        try {
          await controller.syncNow(allowAccountTransfer: true);
        } catch (_) {
          if (context.mounted) {
            _showMessage(context, controller.statusKey ?? 'تعذّرت المزامنة؛ ستبقى البيانات محفوظة في الهاتف');
          }
        }
      }
    } on FirebaseConfigurationMissingException {
      if (context.mounted) {
        _showMessage(context, 'خدمة الحساب غير مهيأة بعد');
      }
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, controller.statusKey ?? 'تعذّرت المزامنة؛ ستبقى البيانات محفوظة في الهاتف');
      }
    }
  }

  void _showMessage(BuildContext context, String arabic) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppText.of(context, arabic))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final user = controller.user;
        return Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  AppText.of(context, 'حساب GPS Bahar'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                if (user == null) ...[
                  Text(
                    AppText.of(
                      context,
                      'الحساب اختياري. يمكنك استعمال GPS Bahar وحفظ بياناتك على الهاتف دون تسجيل الدخول.',
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundImage: user.photoURL == null
                            ? null
                            : NetworkImage(user.photoURL!),
                        child: user.photoURL == null
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.displayName?.trim().isNotEmpty == true
                                  ? user.displayName!
                                  : AppText.of(context, 'حساب Google مرتبط'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              user.email ?? AppText.of(context, 'لا يوجد بريد إلكتروني'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppText.of(
                      context,
                      'تُحفظ النقاط والمسارات المكتملة والإعدادات في هذا الحساب للمزامنة مع أجهزتك.',
                    ),
                  ),
                ],
                if (!controller.isConfigured) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4DD),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      AppText.of(
                        context,
                        'تسجيل الدخول السحابي غير مهيأ في هذه النسخة. يلزم إعداد Firebase الخاص بالتطبيق أولاً. سيظل التطبيق يعمل محلياً كالمعتاد.',
                      ),
                    ),
                  ),
                ],
                if (controller.statusKey != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    AppText.of(context, controller.statusKey!),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (controller.lastSyncResult != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${AppText.of(context, 'النقاط المحفوظة')}: ${controller.lastSyncResult!.waypointCount}   •   ${AppText.of(context, 'المسارات')}: ${controller.lastSyncResult!.trackCount}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 16),
                if (user == null)
                  FilledButton.icon(
                    onPressed: controller.isBusy || !controller.isConfigured
                        ? null
                        : () => _signIn(context),
                    icon: const Icon(Icons.login),
                    label: Text(AppText.of(context, 'تسجيل الدخول باستخدام Google')),
                  )
                else ...[
                  FilledButton.icon(
                    onPressed: controller.isBusy
                        ? null
                        : () => _sync(context),
                    icon: const Icon(Icons.sync),
                    label: Text(AppText.of(context, 'مزامنة الآن')),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: controller.isBusy
                        ? null
                        : () => _signIn(context, chooseAnother: true),
                    icon: const Icon(Icons.switch_account),
                    label: Text(AppText.of(context, 'التبديل إلى حساب Google آخر')),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: controller.isBusy ? null : () => _addAccount(context),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: Text(AppText.of(context, 'إضافة حساب Google آخر إلى الهاتف')),
                ),
                if (user != null) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed:
                        controller.isBusy ? null : controller.signOut,
                    icon: const Icon(Icons.logout),
                    label: Text(AppText.of(context, 'تسجيل الخروج')),
                  ),
                ],
                if (controller.isBusy)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
