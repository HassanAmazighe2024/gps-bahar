import 'package:flutter/material.dart';

import 'menu_detail_page.dart';
import 'menu_list_page.dart';

class DataPage extends StatelessWidget {
  const DataPage({
    super.key,
    required this.onOpenWaypoints,
  });

  final VoidCallback onOpenWaypoints;

  @override
  Widget build(BuildContext context) {
    return MenuListPage(
      title: 'إدارة البيانات',
      items: const [
        'النقاط المحفوظة',
        'المسارات',
        'استيراد',
        'تصدير',
        'حذف الكل',
      ],
      onItemTap: (context, item) {
        if (item == 'النقاط المحفوظة') {
          onOpenWaypoints();
          return true;
        }
        return false;
      },
    );
  }
}
