import 'package:flutter/material.dart';

import 'menu_detail_page.dart';

/// Shared list layout for the dashboard's secondary sections.
class MenuListPage extends StatelessWidget {
  const MenuListPage({
    super.key,
    required this.title,
    required this.items,
  });

  final String title;
  final List<String> items;

  static const Color _headerColor = Color(0xFF7A8A99);
  static const Color _backgroundColor = Color(0xFFF2F2F2);

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          backgroundColor: _headerColor,
          title: Text(
            title,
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
              child: ListTile(
                title: Text(
                  item,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                    height: 0.9,
                  ),
                ),
                trailing: const Icon(Icons.arrow_back_ios, size: 18),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => MenuDetailPage(title: item),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
