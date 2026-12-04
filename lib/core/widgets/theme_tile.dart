import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/pattern_painter.dart';

/// One theme as a card: a frozen preview of its page, a button and its accent dots, then its name in its own type.
class ThemeTile extends StatelessWidget {
  const ThemeTile({
    super.key,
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
                  ThemeSwatch(option: o),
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
class ThemeSwatch extends StatelessWidget {
  const ThemeSwatch({super.key, required this.option});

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
                    ThemeDot(color: o.secondary),
                    const SizedBox(width: 4),
                    ThemeDot(color: o.tertiary),
                    const SizedBox(width: 4),
                    ThemeDot(color: o.hero),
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

class ThemeDot extends StatelessWidget {
  const ThemeDot({super.key, required this.color});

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
