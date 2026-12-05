import 'dart:math' as math;

import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';
import 'package:material_ui/material_ui.dart';

/// A looping street scene for the start of the application: a collection truck drives past three smart bins. Each bin
/// opens its lid as the truck comes near and sends out small sensor pings. Flat colours only.
class CollectorHero extends StatefulWidget {
  const CollectorHero({super.key, this.height = 190});

  final double height;

  @override
  State<CollectorHero> createState() => _CollectorHeroState();
}

class _CollectorHeroState extends State<CollectorHero> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 9));

  @override
  void initState() {
    super.initState();
    _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final still = MediaQuery.of(context).disableAnimations;
    if (still && _c.isAnimating) _c.stop();
    return ClipRRect(
      borderRadius: BorderRadius.circular(p.radius),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _HeroPainter(
              t: still ? 0.42 : _c.value,
              sky: p.hero,
              ink: p.onHero,
              accent: p.tertiary,
              green: p.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroPainter extends CustomPainter {
  const _HeroPainter({required this.t, required this.sky, required this.ink, required this.accent, required this.green});

  final double t;
  final Color sky;
  final Color ink;
  final Color accent;
  final Color green;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..isAntiAlias = true;
    paint.color = sky;
    canvas.drawRect(Offset.zero & size, paint);

    paint.color = ink.withValues(alpha: 0.07);
    canvas.drawCircle(Offset(w * 0.82, h * 0.26), h * 0.16, paint);

    final ground = h * 0.78;
    paint.color = ink.withValues(alpha: 0.12);
    canvas.drawRect(Rect.fromLTWH(0, ground, w, h - ground), paint);
    paint.color = ink.withValues(alpha: 0.28);
    for (var i = 0; i < 9; i++) {
      final x = (i / 9) * w;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x + 6, ground + (h - ground) * 0.5, w / 18, 3), const Radius.circular(2)),
        paint,
      );
    }

    final truckX = (t * 1.5 - 0.25) * w;
    final binSize = h * 0.34;
    for (final fx in const [0.2, 0.52, 0.82]) {
      final bx = w * fx;
      final near = math.max(0.0, 1 - (truckX - bx).abs() / (w * 0.2));
      canvas.save();
      canvas.translate(bx - binSize / 2, ground - binSize + binSize * 0.1);
      BinPainter(
        body: ink,
        cut: sky,
        wheel: ink,
        lid: -9 - 32 * near,
        framed: false,
      ).paint(canvas, Size(binSize, binSize));
      canvas.restore();
      final ping = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (var i = 0; i < 2; i++) {
        final phase = ((t * 4) + i * 0.5 + fx) % 1;
        ping.color = accent.withValues(alpha: (1 - phase) * 0.8);
        canvas.drawArc(
          Rect.fromCircle(center: Offset(bx, ground - binSize * 1.02), radius: 6 + phase * 20),
          -math.pi * 0.85,
          math.pi * 0.7,
          false,
          ping,
        );
      }
    }

    _truck(canvas, Offset(truckX, ground), h * 0.5);
  }

  void _truck(Canvas canvas, Offset base, double s) {
    final paint = Paint()..isAntiAlias = true;
    final bodyW = s * 1.35;
    paint.color = ink;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(base.dx - bodyW, base.dy - s * 0.92, bodyW * 0.68, s * 0.74), const Radius.circular(6)),
      paint,
    );
    paint.color = green;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(base.dx - bodyW + 8, base.dy - s * 0.74, bodyW * 0.68 - 16, s * 0.1), const Radius.circular(3)),
      paint,
    );
    paint.color = accent;
    final cab = Path()
      ..moveTo(base.dx - bodyW * 0.28, base.dy - s * 0.62)
      ..lineTo(base.dx - bodyW * 0.1, base.dy - s * 0.62)
      ..lineTo(base.dx + s * 0.1, base.dy - s * 0.36)
      ..lineTo(base.dx + s * 0.1, base.dy - s * 0.18)
      ..lineTo(base.dx - bodyW * 0.28, base.dy - s * 0.18)
      ..close();
    canvas.drawPath(cab, paint);
    paint.color = sky;
    final window = Path()
      ..moveTo(base.dx - bodyW * 0.22, base.dy - s * 0.55)
      ..lineTo(base.dx - bodyW * 0.11, base.dy - s * 0.55)
      ..lineTo(base.dx + s * 0.02, base.dy - s * 0.36)
      ..lineTo(base.dx - bodyW * 0.22, base.dy - s * 0.36)
      ..close();
    canvas.drawPath(window, paint);
    // The wheels turn exactly as far as the truck drives, so they roll instead of spinning.
    final roll = base.dx / (s * 0.12);
    for (final dx in [-bodyW * 0.72, -bodyW * 0.1]) {
      _wheel(canvas, Offset(base.dx + dx + bodyW * 0.1, base.dy - s * 0.08), s * 0.12, roll);
    }
  }

  void _wheel(Canvas canvas, Offset c, double r, double roll) {
    final paint = Paint()
      ..isAntiAlias = true
      ..color = ink;
    canvas.drawCircle(c, r, paint);
    paint.color = sky;
    canvas.drawCircle(c, r * 0.55, paint);
    paint
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final a = roll;
    for (var i = 0; i < 3; i++) {
      final ang = a + i * math.pi / 3;
      canvas.drawLine(
        Offset(c.dx - math.cos(ang) * r * 0.5, c.dy - math.sin(ang) * r * 0.5),
        Offset(c.dx + math.cos(ang) * r * 0.5, c.dy + math.sin(ang) * r * 0.5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroPainter old) =>
      old.t != t || old.sky != sky || old.ink != ink || old.accent != accent || old.green != green;
}
