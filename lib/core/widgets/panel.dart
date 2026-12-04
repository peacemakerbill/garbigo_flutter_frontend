import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// A flat card: solid surface colour, a one pixel hairline, no blur and no glow. A card that can be opened lifts a little
/// and shows its accent edge when the pointer is over it, so it is clear it can be pressed.
class Panel extends StatefulWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.radius,
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  State<Panel> createState() => _PanelState();
}

class _PanelState extends State<Panel> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = BorderRadius.circular(widget.radius ?? p.radius);
    final tappable = widget.onTap != null;
    final lifted = tappable && _hover;
    final decorated = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: widget.color ?? p.surface,
        borderRadius: shape,
        border: Border.all(
          color: lifted ? tint(p.primary, 0.6) : (widget.borderColor ?? p.outline),
          width: 1,
        ),
        boxShadow: lifted
            ? const [BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 6))]
            : const <BoxShadow>[],
      ),
      child: Padding(padding: widget.padding, child: widget.child),
    );
    if (!tappable) return decorated;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: Colors.transparent,
        borderRadius: shape,
        child: InkWell(
          borderRadius: shape,
          onTap: widget.onTap,
          child: decorated,
        ),
      ),
    );
  }
}

/// Fades and lifts its child into place once.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offset = 16,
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
