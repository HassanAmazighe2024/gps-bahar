import 'package:material_ui/material_ui.dart';

import 'menu_list_page.dart';

class SystemInfoPage extends StatelessWidget {
  const SystemInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MenuListPage(
      title: 'معلومات النظام',
      items: [
        'الإصدار',
        'الجهاز',
        'النظام',
        'الترخيص',
        'الدعم',
      ],
    );
  }
}
