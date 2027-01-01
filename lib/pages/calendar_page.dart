import 'package:material_ui/material_ui.dart';

import 'menu_list_page.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MenuListPage(
      title: 'التقويم البحري',
      items: [
        'المد والجزر',
        'شروق الشمس',
        'غروب الشمس',
        'القمر',
        'التقويم',
      ],
    );
  }
}
