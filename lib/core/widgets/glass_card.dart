import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.radius,
    this.blur = 16,
    this.opacity = 0.74,
    this.onTap,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? radius;
  final double blur;
  final double opacity;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = radius ?? p.radius * 1.4;
    final shape = BorderRadius.circular(r);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: shape,
        color: gradient == null ? tint(p.surface, opacity) : null,
        gradient: gradient,
        border: Border.all(color: tint(p.outline, 0.75), width: 1),
        boxShadow: [
          BoxShadow(
            color: tint(p.isDark ? Colors.black : p.primary, p.isDark ? 0.40 : 0.16),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );

    final blurred = ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: content,
      ),
    );

    if (onTap == null) return blurred;
    return Material(
      color: Colors.transparent,
      borderRadius: shape,
      child: InkWell(
        borderRadius: shape,
        onTap: onTap,
        child: blurred,
      ),
    );
  }
}

class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 650),
    this.offset = 22,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offset;

  @override
  Widget build(BuildContext context) {
    final total = duration + delay;
    final start = total.inMilliseconds == 0
        ? 0.0
        : delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * offset),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
