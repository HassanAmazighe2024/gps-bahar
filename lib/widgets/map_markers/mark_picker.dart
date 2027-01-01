import 'package:material_ui/material_ui.dart';

import '../../models/mark_type.dart';
import '../../utils/app_text.dart';
import 'mark_icon.dart';

/// Interactive marker control used by the MARK save dialog.
class MarkPickerButton extends StatelessWidget {
  const MarkPickerButton({
    super.key,
    required this.markType,
    required this.onSelected,
  });

  final MarkType? markType;
  final ValueChanged<MarkType> onSelected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('markPickerButton'),
      onTap: () async {
        final selected = await showMarkPicker(context);
        if (selected != null && context.mounted) {
          onSelected(selected);
        }
      },
      child: Container(
        width: 62,
        height: 62,
        decoration: const BoxDecoration(
          color: Color(0xFFDDE3E8),
          shape: BoxShape.circle,
        ),
        child: markType == null
            ? const Icon(
                Icons.flag,
                size: 32,
                color: Color(0xFF2F3A44),
              )
            : MarkIcon(markType!, size: 42),
      ),
    );
  }
}

/// Displays the DartPad marker set and returns the selected type.
Future<MarkType?> showMarkPicker(BuildContext context) {
  return showModalBottomSheet<MarkType>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      final screenHeight = MediaQuery.of(sheetContext).size.height;
      return SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(maxHeight: screenHeight * 0.55),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  (constraints.maxWidth / 72).floor().clamp(4, 8).toInt();
              final cellWidth = (constraints.maxWidth - 24 - (columns - 1) * 8) /
                  columns;
              final iconSize =
                  (cellWidth * 0.52).clamp(24.0, 40.0).toDouble();
              final labelSize =
                  (cellWidth * 0.14).clamp(10.0, 13.0).toDouble();

              return GridView.builder(
                shrinkWrap: true,
                itemCount: MarkType.values.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.82,
                ),
                itemBuilder: (context, index) {
                  final type = MarkType.values[index];
                  return Material(
                    color: const Color(0xFFF2F2F2),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.pop(sheetContext, type),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            MarkIcon(type, size: iconSize),
                            const SizedBox(height: 3),
                            Text(
                              AppText.of(context, type.label),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: labelSize,
                                color: const Color(0xFF2F3A44),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
    },
  );
}
