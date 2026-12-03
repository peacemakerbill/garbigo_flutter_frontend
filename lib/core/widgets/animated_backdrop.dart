import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/clock.dart';
import 'package:garbigo_frontend/core/widgets/pattern_painter.dart';

/// The page: one flat colour with the theme's texture drawn over it as fine line work. Changing theme cross fades.
class AnimatedBackdrop extends StatelessWidget {
  const AnimatedBackdrop({
    super.key,
    required this.palette,
    required this.child,
  });

  final GarbigoPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 600),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          layoutBuilder: (current, previous) => Stack(
            fit: StackFit.expand,
            children: <Widget>[...previous, if (current != null) current],
          ),
          child: _BackdropLayer(
            key: ValueKey<String>(palette.id),
            palette: palette,
          ),
        ),
        child,
      ],
    );
  }
}

class _BackdropLayer extends StatelessWidget {
  const _BackdropLayer({super.key, required this.palette});

  final GarbigoPalette palette;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedClock(
        builder: (context, time) {
          return RepaintBoundary(
            child: LayoutBuilder(
              builder: (context, box) {
                final size = box.biggest.isFinite
                    ? box.biggest
                    : MediaQuery.of(context).size;
                return CustomPaint(
                  size: Size.infinite,
                  isComplex: true,
                  willChange: true,
                  painter: PatternPainter(
                    kind: palette.pattern,
                    colors: PatternColors.forPage(palette, size),
                    time: time,
                    fillColor: palette.background,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
