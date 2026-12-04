import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/appearance.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/theme/theme_controller.dart';
import 'package:garbigo_frontend/core/widgets/theme_tile.dart';

/// Everything about how the app looks in one place: the theme, the font and where the menu sits. It is used inside the
/// appearance dialog and on the Appearance page under Account. Choices apply at once and are remembered on this device.
class AppearancePanel extends ConsumerWidget {
  const AppearancePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final current = ref.watch(themeControllerProvider);
    final appearance = ref.watch(appearanceProvider);
    final themes = ref.read(themeControllerProvider.notifier);
    final looks = ref.read(appearanceProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading('Theme', 'Colours, texture and corner shape.'),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: GarbigoPalettes.all.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: 156,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, i) {
            final option = GarbigoPalettes.all[i];
            return ThemeTile(
              option: option,
              selected: option.id == current.id,
              onTap: () => themes.select(option.id),
            );
          },
        ),
        const SizedBox(height: 28),
        const _Heading('Font', 'Pick the type used for headings and text. It stays the same when you change theme.'),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: FontOption.all.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 300,
            mainAxisExtent: 112,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, i) {
            final option = FontOption.all[i];
            return _FontCard(
              option: option,
              selected: option.id == appearance.fontId,
              onTap: () => looks.setFont(option.id),
            );
          },
        ),
        const SizedBox(height: 28),
        const _Heading('Text size', 'Make everything larger or smaller. It applies to the whole app straight away.'),
        const SizedBox(height: 12),
        _TextSizeControl(
          scale: appearance.textScale,
          onChanged: looks.setTextScale,
        ),
        const SizedBox(height: 28),
        const _Heading('Menu', 'Where the main menus sit.'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final style in NavStyle.values)
              _NavCard(
                style: style,
                selected: style == appearance.navStyle,
                onTap: () => looks.setNavStyle(style),
              ),
          ],
        ),
        const SizedBox(height: 28),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () {
              themes.select(GarbigoPalettes.defaultId);
              looks.reset();
            },
            icon: const Icon(Icons.restart_alt, size: 18),
            label: const Text('Reset to defaults'),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.textStrong,
              side: BorderSide(color: p.outline),
            ),
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.note);

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: p.textStrong,
            fontFamily: p.displayFont,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 2),
        Text(note, style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.35)),
      ],
    );
  }
}

class _FontCard extends StatelessWidget {
  const _FontCard({required this.option, required this.selected, required this.onTap});

  final FontOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final display = option.display ?? p.displayFont;
    final body = option.body ?? p.bodyFont;
    final radius = BorderRadius.circular((p.radius * 0.8).clamp(4.0, 16.0).toDouble());
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: selected ? p.primary : p.outline, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular((p.radius * 0.5).clamp(2.0, 10.0).toDouble()),
                ),
                child: Text(
                  'Aa',
                  style: TextStyle(
                    color: p.primary,
                    fontFamily: display,
                    fontWeight: FontWeight.w700,
                    fontSize: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            option.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textStrong,
                              fontFamily: display,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (selected) Icon(Icons.check_circle, size: 18, color: p.primary),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      option.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontFamily: body, fontSize: 12, height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavCard extends StatelessWidget {
  const _NavCard({required this.style, required this.selected, required this.onTap});

  final NavStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular((p.radius * 0.8).clamp(4.0, 16.0).toDouble());
    return SizedBox(
      width: 220,
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? p.primary : p.outline, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _NavSketch(style: style),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        style.label,
                        style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                    if (selected) Icon(Icons.check_circle, size: 18, color: p.primary),
                  ],
                ),
                const SizedBox(height: 2),
                Text(style.note, style: TextStyle(color: p.textMuted, fontSize: 12, height: 1.3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tiny drawing of a window with the menu where the style puts it.
class _NavSketch extends StatelessWidget {
  const _NavSketch({required this.style});

  final NavStyle style;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(2)),
        );
    Widget block({double? w, double? h}) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: p.outline, borderRadius: BorderRadius.circular(2)),
        );
    final side = Row(
      children: [
        Container(
          width: 26,
          color: p.surfaceAlt,
          padding: const EdgeInsets.all(5),
          child: Column(children: [bar(16, 5), const SizedBox(height: 4), block(w: 16, h: 5), const SizedBox(height: 4), block(w: 16, h: 5)]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [block(w: 50, h: 6), const SizedBox(height: 5), block(h: 22)]),
          ),
        ),
      ],
    );
    final bottom = Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [block(w: 50, h: 6), const SizedBox(height: 5), block(h: 18)]),
          ),
        ),
        Container(
          height: 16,
          color: p.surfaceAlt,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [bar(14, 5), block(w: 14, h: 5), block(w: 14, h: 5), block(w: 14, h: 5)]),
        ),
      ],
    );
    final both = Row(
      children: [
        Expanded(child: side),
        const SizedBox(width: 6),
        SizedBox(width: 40, child: bottom),
      ],
    );
    return Container(
      height: 64,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: p.outline),
      ),
      child: switch (style) {
        NavStyle.side => side,
        NavStyle.bottom => bottom,
        NavStyle.auto => both,
      },
    );
  }
}


/// A slider with small and large steps and a line of sample text, so the size can be judged before settling on it.
class _TextSizeControl extends StatelessWidget {
  const _TextSizeControl({required this.scale, required this.onChanged});

  final double scale;
  final ValueChanged<double> onChanged;

  static const List<(String, double)> _steps = [
    ('Small', 0.9),
    ('Normal', 1.0),
    ('Large', 1.15),
    ('Larger', 1.3),
    ('Largest', 1.5),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final percent = (scale * 100).round();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(p.radius),
        border: Border.all(color: p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('A', style: TextStyle(color: p.textMuted, fontSize: 13, fontWeight: FontWeight.w700)),
              Expanded(
                child: Slider(
                  value: scale.clamp(Appearance.minTextScale, Appearance.maxTextScale).toDouble(),
                  min: Appearance.minTextScale,
                  max: Appearance.maxTextScale,
                  divisions: 16,
                  label: '$percent%',
                  onChanged: onChanged,
                ),
              ),
              Text('A', style: TextStyle(color: p.textMuted, fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(width: 12),
              SizedBox(
                width: 52,
                child: Text(
                  '$percent%',
                  textAlign: TextAlign.end,
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final step in _steps)
                ChoiceChip(
                  label: Text(step.$1),
                  selected: (scale - step.$2).abs() < 0.01,
                  onSelected: (_) => onChanged(step.$2),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'A collector arrives between 9:00 and 11:00. Pickups are paid from your wallet once they are done.',
            style: TextStyle(color: p.textMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}
