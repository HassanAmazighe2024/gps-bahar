import 'package:material_ui/material_ui.dart';

import 'menu_detail_page.dart';
import '../utils/app_text.dart';

/// Shared list layout for the dashboard's secondary sections.
class MenuListPage extends StatelessWidget {
  const MenuListPage({
    super.key,
    required this.title,
    required this.items,
    this.onItemTap,
  });

  final String title;
  final List<String> items;
  final bool Function(BuildContext context, String item)? onItemTap;

  static const Color _headerColor = Color(0xFF7A8A99);
  static const Color _backgroundColor = Color(0xFFF2F2F2);

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          backgroundColor: _headerColor,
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
        body: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];

            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: ListTile(
                title: Text(
                  AppText.of(context, item),
                  textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                    height: 0.9,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    AppText.of(context, MenuDetailPage.summaryFor(item)),
                    textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                      height: 1.35,
                    ),
                  ),
                ),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () {
                  final handled = onItemTap?.call(context, item) ?? false;
                  if (handled) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => MenuDetailPage(title: item),
                    ),
                  );
                },
              ),
              ),
            );
          },
        ),
      ),
    );
  }
}
