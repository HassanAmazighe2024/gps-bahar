import 'package:flutter/material.dart';

import 'menu_list_page.dart';

class DataPage extends StatelessWidget {
  const DataPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MenuListPage(
      title: 'إدارة البيانات',
      items: [
        'النقاط المحفوظة',
        'المسارات',
        'استيراد',
        'تصدير',
        'حذف الكل',
      ],
    );
  }
}
