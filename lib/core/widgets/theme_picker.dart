import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/appearance_panel.dart';

/// The small square button that opens the appearance dialog.
class ThemePickerButton extends ConsumerWidget {
  const ThemePickerButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final radius = BorderRadius.circular((p.radius * 0.7).clamp(2.0, 14.0).toDouble());
    return Tooltip(
      message: 'Appearance',
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: p.outline),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => showThemePicker(context),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(Icons.palette_outlined, color: p.textStrong, size: 20),
          ),
        ),
      ),
    );
  }
}

Future<void> showThemePicker(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x99000000),
    builder: (dialogContext) => const _ThemePickerDialog(),
  );
}

class _ThemePickerDialog extends ConsumerWidget {
  const _ThemePickerDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final screen = MediaQuery.of(context).size;
    final maxHeight = screen.height - 48;

    return Dialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(p.radius),
        side: BorderSide(color: p.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 940,
          maxHeight: maxHeight < 320 ? 320 : maxHeight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Appearance',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Ten themes, ten fonts and your choice of menu.',
                          style: TextStyle(color: p.textMuted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: p.textMuted),
                  ),
                ],
              ),
            ),
            Divider(color: p.outline),
            const Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: AppearancePanel(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

