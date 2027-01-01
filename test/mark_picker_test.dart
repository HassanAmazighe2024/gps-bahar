import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/mark_type.dart';
import 'package:gps_bahar/widgets/map_markers/mark_picker.dart';

void main() {
  testWidgets('MARK symbol button opens the picker and returns its selection',
      (tester) async {
    MarkType? selectedMark;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: Center(
            child: MarkPickerButton(
              markType: null,
              onSelected: (markType) => selectedMark = markType,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('markPickerButton')));
    await tester.pumpAndSettle();

    expect(find.text('Rocks'), findsOneWidget);
    await tester.tap(find.text('Rocks'));
    await tester.pumpAndSettle();

    expect(selectedMark, MarkType.rocks);
  });
}
