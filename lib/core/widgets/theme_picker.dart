import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/theme/theme_controller.dart';
import 'package:garbigo_frontend/core/widgets/pattern_painter.dart';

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
    final current = ref.watch(themeControllerProvider);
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
                          'Ten looks, each with its own texture, type and corners.',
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
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.all(20),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 270,
                  mainAxisExtent: 196,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                ),
                itemCount: GarbigoPalettes.all.length,
                itemBuilder: (context, index) {
                  final option = GarbigoPalettes.all[index];
                  return _ThemeTile(
                    option: option,
                    selected: option.id == current.id,
                    onTap: () =>
                        ref.read(themeControllerProvider.notifier).select(option.id),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final GarbigoPalette option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final o = option;
    final radius = BorderRadius.circular((o.radius * 0.8).clamp(4.0, 16.0).toDouble());
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? p.primary : p.outline,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Swatch(option: o),
                  if (selected)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: p.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.check, size: 15, color: p.onPrimary),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textStrong,
                      fontFamily: o.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    o.tagline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A frozen preview of a theme: its page colour and texture, a card with a button and the accent dots.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.option});

  final GarbigoPalette option;

  static final ValueNotifier<double> _still = ValueNotifier<double>(9.0);

  @override
  Widget build(BuildContext context) {
    final o = option;
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: PatternPainter(
                  kind: o.pattern,
                  colors: PatternColors.forPage(o, size).scaled(0.62),
                  time: _still,
                  fillColor: o.background,
                ),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: o.surface,
                  borderRadius: BorderRadius.circular(
                    (o.radius * 0.5).clamp(2.0, 9.0).toDouble(),
                  ),
                  border: Border.all(color: o.outline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 12,
                      decoration: BoxDecoration(
                        color: o.primary,
                        borderRadius: BorderRadius.circular(
                          (o.radius * 0.3).clamp(1.0, 6.0).toDouble(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _Dot(color: o.secondary),
                    const SizedBox(width: 4),
                    _Dot(color: o.tertiary),
                    const SizedBox(width: 4),
                    _Dot(color: o.hero),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
