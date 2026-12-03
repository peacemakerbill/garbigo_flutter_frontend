import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

class GarbigoMark extends StatefulWidget {
  const GarbigoMark({
    super.key,
    this.size = 96,
    this.primary,
    this.secondary,
    this.tertiary,
  });

  final double size;
  final Color? primary;
  final Color? secondary;
  final Color? tertiary;

  @override
  State<GarbigoMark> createState() => _GarbigoMarkState();
}

class _GarbigoMarkState extends State<GarbigoMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _MarkPainter(
            animation: _controller,
            primary: widget.primary ?? p.primary,
            secondary: widget.secondary ?? p.secondary,
            tertiary: widget.tertiary ?? p.tertiary,
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.animation,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final center = size.center(Offset.zero);
    final radius = size.width * 0.38;
    final stroke = size.width * 0.085;
    final colors = [primary, secondary, tertiary];
    const sweep = math.pi * 2 / 3 - 0.55;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi * 2 * t);
    for (var i = 0; i < 3; i++) {
      final start = i * math.pi * 2 / 3 - math.pi / 2 + 0.2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke
        ..color = colors[i];
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius),
        start,
        sweep,
        false,
        paint,
      );
      final endAngle = start + sweep;
      final tip = Offset(
        radius * math.cos(endAngle),
        radius * math.sin(endAngle),
      );
      final tangent = Offset(-math.sin(endAngle), math.cos(endAngle));
      final normal = Offset(math.cos(endAngle), math.sin(endAngle));
      final head = size.width * 0.12;
      final arrow = Path()
        ..moveTo(tip.dx + tangent.dx * head, tip.dy + tangent.dy * head)
        ..lineTo(tip.dx + normal.dx * head * 0.8, tip.dy + normal.dy * head * 0.8)
        ..lineTo(tip.dx - normal.dx * head * 0.8, tip.dy - normal.dy * head * 0.8)
        ..close();
      canvas.drawPath(arrow, Paint()..color = colors[i]);
    }
    canvas.restore();

    final pulse = 0.5 + 0.5 * math.sin(math.pi * 2 * t * 3);
    final leafScale = 0.9 + 0.1 * pulse;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(leafScale);
    final leafSize = size.width * 0.20;
    final leaf = Path()
      ..moveTo(0, leafSize)
      ..quadraticBezierTo(-leafSize * 1.1, 0, 0, -leafSize)
      ..quadraticBezierTo(leafSize * 1.1, 0, 0, leafSize)
      ..close();
    canvas.drawPath(
      leaf,
      Paint()
        ..shader = LinearGradient(
          colors: [secondary, primary],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: leafSize * 1.4)),
    );
    canvas.drawLine(
      Offset(0, leafSize * 0.8),
      Offset(0, -leafSize * 0.6),
      Paint()
        ..color = tint(Colors.white, 0.7)
        ..strokeWidth = size.width * 0.018
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.tertiary != tertiary;
  }
}
