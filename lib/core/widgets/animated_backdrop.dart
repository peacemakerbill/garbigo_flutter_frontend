import 'package:flutter/material.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/pattern_painter.dart';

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
          duration: const Duration(milliseconds: 750),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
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

class _BackdropLayer extends StatefulWidget {
  const _BackdropLayer({super.key, required this.palette});

  final GarbigoPalette palette;

  @override
  State<_BackdropLayer> createState() => _BackdropLayerState();
}

class _BackdropLayerState extends State<_BackdropLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.palette.pattern.cycle,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _reduceMotion = reduce;
    if (reduce) {
      _controller.stop();
      _controller.value = 0.35;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          isComplex: true,
          willChange: !_reduceMotion,
          painter: PatternPainter(
            palette: widget.palette,
            animation: _controller,
          ),
        ),
      ),
    );
  }
}
