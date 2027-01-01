import 'package:material_ui/material_ui.dart';

import 'menu_list_page.dart';

class DataPage extends StatelessWidget {
  const DataPage({
    super.key,
    required this.onOpenWaypoints,
    required this.onOpenTracks,
    required this.onExportData,
  });

  final VoidCallback onOpenWaypoints;
  final VoidCallback onOpenTracks;
  final VoidCallback onExportData;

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
        if (item == 'تصدير') {
          onExportData();
          return true;
        }
        return false;
      },
    );
  }
}
