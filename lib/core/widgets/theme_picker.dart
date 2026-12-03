import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/theme/theme_controller.dart';

class ThemePickerButton extends ConsumerWidget {
  const ThemePickerButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Tooltip(
      message: 'Change theme',
      child: Material(
        color: tint(p.surface, 0.78),
        shape: CircleBorder(side: BorderSide(color: tint(p.outline, 0.8))),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => showThemePicker(context),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Icon(Icons.palette_outlined, color: p.primary, size: 22),
          ),
        ),
      ),
    );
  }
}

Future<void> showThemePicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (sheetContext) => const _ThemePickerSheet(),
  );
}

class _ThemePickerSheet extends ConsumerWidget {
  const _ThemePickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themeControllerProvider);
    final p = context.palette;
    final width = MediaQuery.of(context).size.width;
    final columns = width > 980 ? 5 : (width > 700 ? 4 : (width > 480 ? 3 : 2));

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040, maxHeight: 640),
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(p.radius * 1.5),
              border: Border.all(color: p.outline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Choose your look',
                        style: TextStyle(
                          color: p.textStrong,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: p.textMuted),
                    ),
                  ],
                ),
                Text(
                  'Ten themes, each with its own animated background. Your choice is remembered on this device.',
                  style: TextStyle(color: p.textMuted, fontSize: 13.5),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: GridView.builder(
                    shrinkWrap: true,
                    itemCount: GarbigoPalettes.all.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.18,
                    ),
                    itemBuilder: (context, index) {
                      final option = GarbigoPalettes.all[index];
                      return _ThemeTile(
                        option: option,
                        selected: option.id == current.id,
                        onTap: () => ref
                            .read(themeControllerProvider.notifier)
                            .select(option.id),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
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
    final borderRadius = BorderRadius.circular(option.radius);
    return InkWell(
      borderRadius: borderRadius,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            colors: [
              option.backdropTop,
              option.backdropMid,
              option.backdropBottom,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: selected ? option.primary : option.outline,
            width: selected ? 2.4 : 1,
          ),
          boxShadow: selected
              ? [BoxShadow(color: tint(option.primary, 0.35), blurRadius: 16)]
              : const [],
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Swatch(color: option.primary),
                const SizedBox(width: 6),
                _Swatch(color: option.secondary),
                const SizedBox(width: 6),
                _Swatch(color: option.tertiary),
                const Spacer(),
                if (selected)
                  Icon(Icons.check_circle, color: option.primary, size: 20),
              ],
            ),
            const Spacer(),
            Text(
              option.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: option.textStrong,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              option.tagline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: option.textMuted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white54),
      ),
    );
  }
}
