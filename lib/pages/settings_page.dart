import 'package:flutter/material.dart';

import 'menu_list_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MenuListPage(
      title: 'الإعدادات',
      items: [
        'اللغة',
        'الوحدات',
        'السطوع',
        'الصوت',
        'إعادة الضبط',
      ],
    );
  }
}
