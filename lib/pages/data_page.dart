import 'package:flutter/material.dart';

import 'menu_list_page.dart';

class DataPage extends StatelessWidget {
  const DataPage({
    super.key,
    required this.onOpenWaypoints,
    required this.onOpenTracks,
  });

  final VoidCallback onOpenWaypoints;
  final VoidCallback onOpenTracks;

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
        if (item == 'المسارات') {
          onOpenTracks();
          return true;
        }
        return false;
      },
    );
  }
}
