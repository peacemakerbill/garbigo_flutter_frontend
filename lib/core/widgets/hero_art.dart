import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/clock.dart';
import 'package:garbigo_frontend/core/widgets/pattern_painter.dart';

double _fract(double x) => x - x.floorToDouble();
double _hash(num n) => _fract(math.sin(n * 127.1 + 311.7) * 43758.5453);

/// The street scene used on hero panels: a skyline, smart bins reporting their fill level, a collection truck driving
/// through and the route between two pick up points. Flat shapes in the palette colours, drawn over the theme's own
/// texture.
class HeroArtPainter extends CustomPainter {
  HeroArtPainter({
    required this.palette,
    required this.time,
    this.withTexture = true,
    this.scene = true,
  }) : super(repaint: time);

  final GarbigoPalette palette;
  final ValueListenable<double> time;
  final bool withTexture;
  final bool scene;

  final Pen _pen = Pen();
  Size _textureSize = Size.zero;
  PatternPainter? _sizedTexture;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final t = time.value;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.hero);

    if (withTexture) {
      if (_sizedTexture == null || _textureSize != size) {
        _textureSize = size;
        _sizedTexture = PatternPainter(
          kind: palette.pattern,
          colors: PatternColors.forHero(palette, size),
          time: time,
        );
      }
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = const Color(0x8CFFFFFF),
      );
      _sizedTexture!.paint(canvas, size);
      canvas.restore();
    }
    if (scene) _scene(canvas, w, h, t);
    canvas.restore();
  }

  void _scene(Canvas c, double w, double h, double t) {
    final p = palette;
    final s = math.min(math.min(w / 520, h / 420), 1.6);
    final gy = h * 0.84;

    // moon rings
    final mx = w * 0.8;
    final my = h * 0.2;
    for (var i = 0; i < 5; i++) {
      _pen.ring(c, mx, my, (22 + i * 14) * s, tint(p.onHero, 0.22 - i * 0.04),
          i == 0 ? 2 : 1);
    }

    // skyline
    var x = -10.0;
    var bi = 0;
    while (x < w) {
      final bw = (30 + _hash(bi + 3) * 38) * s;
      final bh = (46 + _hash(bi + 9) * 120) * s;
      _pen.rect(c, x, gy - bh, bw, bh, tint(p.onHero, 0.055));
      for (var wy = gy - bh + 8 * s; wy < gy - 10 * s; wy += 11 * s) {
        for (var wx = x + 6 * s; wx < x + bw - 6 * s; wx += 9 * s) {
          final lit = _hash(bi * 91 + wx * 0.13 + wy * 0.07) > 0.78;
          _pen.rect(c, wx, wy, 3 * s, 4 * s,
              lit ? tint(p.tertiary, 0.5) : tint(p.onHero, 0.07));
        }
      }
      x += bw + (4 + _hash(bi + 17) * 10) * s;
      bi++;
    }

    // road
    _pen.rect(c, 0, gy, w, h - gy, tint(p.onHero, 0.07));
    _pen.line(c, 0, gy, w, gy, tint(p.onHero, 0.45), 1.5);
    final laneY = gy + (h - gy) * 0.5;
    final dash = 16 * s;
    final gap = 14 * s;
    final shift = (t * 40 * s) % (dash + gap);
    for (var dx = -(dash + gap) + shift; dx < w; dx += dash + gap) {
      _pen.line(c, dx, laneY, dx + dash, laneY, tint(p.onHero, 0.3), 2);
    }

    // route over the bins
    final bx = <double>[w * 0.2, w * 0.37, w * 0.54];
    final route = Path()
      ..moveTo(bx[0], gy - 150 * s)
      ..cubicTo(bx[0] + 60 * s, gy - 205 * s, bx[2] - 60 * s, gy - 205 * s,
          bx[2], gy - 150 * s);
    for (final m in route.computeMetrics()) {
      const step = 10.0;
      final off = (t * 18) % step;
      for (var d = off; d < m.length; d += step) {
        final pos = m.getTangentForOffset(d);
        if (pos != null) {
          _pen.dot(c, pos.position.dx, pos.position.dy, 1.4, tint(p.onHero, 0.5));
        }
      }
      final travel = m.getTangentForOffset((t * 60 * s) % m.length);
      if (travel != null) {
        _pen.dot(c, travel.position.dx, travel.position.dy, 3.4 * s,
            tint(p.tertiary, 1));
      }
    }

    // bins
    final bodies = <Color>[p.primary, p.secondary, p.tertiary];
    final lids = <Color>[p.secondary, p.primary, p.primary];
    final scales = <double>[1.15, 1.0, 0.88];
    for (var b = 0; b < 3; b++) {
      _bin(c, bx[b], gy - 2, scales[b] * s, bodies[b], lids[b], t, b);
    }
    _pin(c, bx[0], gy - 135 * s, s, p.tertiary, p.hero);
    _pin(c, bx[2], gy - 135 * s, s, p.tertiary, p.hero);

    // truck
    final span = w + 260 * s;
    final tx = -200 * s + ((t * 26 * s) % span);
    _truck(c, tx, gy, s, t);
  }

  void _bin(Canvas c, double cx, double gy, double s, Color body, Color lid,
      double t, int idx) {
    final p = palette;
    final bw = 64 * s;
    final bh = 84 * s;
    final top = gy - bh;
    final shell = Path()
      ..moveTo(cx - bw / 2, top)
      ..lineTo(cx + bw / 2, top)
      ..lineTo(cx + bw / 2 - 5 * s, gy)
      ..lineTo(cx - bw / 2 + 5 * s, gy)
      ..close();
    _pen.fill(c, shell, body);
    _pen.rrect(c, cx - bw / 2 - 5 * s, top - 11 * s, bw + 10 * s, 12 * s, 3 * s, lid);
    _pen.rrect(c, cx - 9 * s, top - 17 * s, 18 * s, 7 * s, 3 * s, lid);
    for (var i = -1; i <= 1; i++) {
      _pen.line(c, cx + i * 17 * s, top + 8 * s, cx + i * 15 * s, gy - 8 * s,
          tint(p.hero, 0.18), 1.2);
    }
    final level = (2 + 2.4 * (0.5 + 0.5 * math.sin(t * 0.35 + idx * 1.9))).floor();
    _pen.rrect(c, cx - 14 * s, top + 22 * s, 28 * s, 34 * s, 4 * s,
        tint(p.hero, 0.30));
    for (var i = 0; i < 4; i++) {
      final lit = i < level;
      _pen.rrect(
        c,
        cx - 9 * s,
        top + 26 * s + (3 - i) * 7 * s,
        18 * s,
        4.6 * s,
        1.5 * s,
        lit ? tint(i >= 3 ? p.warning : p.onHero, 0.95) : tint(p.hero, 0.30),
      );
    }
    for (var i = 0; i < 3; i++) {
      final ph = (t * 0.55 + idx * 0.31 + i / 3) % 1;
      final r = (10 + ph * 30) * s;
      _pen.arc(c, cx, top - 24 * s, r, math.pi * 1.22, math.pi * 0.56,
          tint(p.secondary, (1 - ph) * 0.8), 1.6);
    }
    _pen.dot(c, cx, top - 24 * s, 2.4 * s, tint(p.secondary, 1));
  }

  void _pin(Canvas c, double x, double y, double s, Color col, Color hole) {
    final drop = Path()
      ..moveTo(x, y)
      ..cubicTo(x - 14 * s, y - 12 * s, x - 9 * s, y - 24 * s, x, y - 24 * s)
      ..cubicTo(x + 9 * s, y - 24 * s, x + 14 * s, y - 12 * s, x, y)
      ..close();
    _pen.fill(c, drop, col);
    _pen.dot(c, x, y - 15 * s, 3 * s, hole);
  }

  void _truck(Canvas c, double x, double gy, double s, double t) {
    final p = palette;
    final bodyW = 118 * s;
    final bodyH = 62 * s;
    final cabW = 44 * s;
    final cabH = 48 * s;
    final bx = x;
    final by = gy - 16 * s - bodyH;
    _pen.rrect(c, bx, by, bodyW, bodyH, 6 * s, p.primary);
    _pen.line(c, bx + bodyW * 0.33, by + 6 * s, bx + bodyW * 0.33,
        by + bodyH - 6 * s, const Color(0x2E000000), 1.2);
    _pen.line(c, bx + bodyW * 0.66, by + 6 * s, bx + bodyW * 0.66,
        by + bodyH - 6 * s, const Color(0x2E000000), 1.2);
    // chasing arrows
    final mx = bx + bodyW * 0.5;
    final my = by + bodyH * 0.5;
    for (var i = 0; i < 3; i++) {
      final a0 = i * 2 * math.pi / 3 - math.pi / 2 + 0.35;
      const sweep = 1.55;
      final a1 = a0 + sweep;
      _pen.arc(c, mx, my, 13 * s, a0, sweep, tint(p.onPrimary, 0.95), 3.2 * s);
      final ex = mx + 13 * s * math.cos(a1);
      final ey = my + 13 * s * math.sin(a1);
      final tx = -math.sin(a1);
      final ty = math.cos(a1);
      final head = Path()
        ..moveTo(ex + tx * 6 * s, ey + ty * 6 * s)
        ..lineTo(ex - ty * 4.2 * s, ey + tx * 4.2 * s)
        ..lineTo(ex + ty * 4.2 * s, ey - tx * 4.2 * s)
        ..close();
      _pen.fill(c, head, tint(p.onPrimary, 0.95));
    }
    _pen.rrect(c, bx - 9 * s, by + bodyH - 22 * s, 12 * s, 22 * s, 3 * s, p.tertiary);
    // cab
    final cx = bx + bodyW + 3 * s;
    final cy = gy - 16 * s - cabH;
    final cab = Path()
      ..moveTo(cx, cy)
      ..lineTo(cx + cabW * 0.62, cy)
      ..lineTo(cx + cabW, cy + cabH * 0.5)
      ..lineTo(cx + cabW, cy + cabH)
      ..lineTo(cx, cy + cabH)
      ..close();
    _pen.fill(c, cab, p.secondary);
    final glass = Path()
      ..moveTo(cx + 5 * s, cy + 6 * s)
      ..lineTo(cx + cabW * 0.56, cy + 6 * s)
      ..lineTo(cx + cabW - 8 * s, cy + cabH * 0.46)
      ..lineTo(cx + 5 * s, cy + cabH * 0.46)
      ..close();
    _pen.fill(c, glass, tint(p.hero, 0.85));
    final on = math.sin(t * 5) > 0;
    _pen.rrect(c, cx + 8 * s, cy - 7 * s, 12 * s, 7 * s, 2 * s,
        tint(p.tertiary, on ? 1 : 0.45));
    _pen.rrect(c, bx - 4 * s, gy - 20 * s, bodyW + cabW + 10 * s, 6 * s, 2 * s,
        tint(p.onHero, 0.35));
    final wheels = <double>[bx + 24 * s, bx + bodyW - 6 * s, cx + cabW - 12 * s];
    for (final wx in wheels) {
      _pen.dot(c, wx, gy - 10 * s, 10 * s, const Color(0xFF0B0B0B));
      _pen.dot(c, wx, gy - 10 * s, 4.2 * s, tint(p.onHero, 0.8));
      // Rolling: the truck covers 26 px a second and the wheel is 10 px in radius, so the spokes turn 2.6 rad a second.
      final a = t * 2.6;
      _pen.line(
          c,
          wx + math.cos(a) * 3 * s,
          gy - 10 * s + math.sin(a) * 3 * s,
          wx - math.cos(a) * 3 * s,
          gy - 10 * s - math.sin(a) * 3 * s,
          p.hero,
          1.2);
    }
  }

  @override
  bool shouldRepaint(covariant HeroArtPainter old) =>
      old.palette.id != palette.id ||
      old.withTexture != withTexture ||
      old.scene != scene;
}

/// A solid hero colour panel with the theme's texture behind its content. With [scene] on it also draws the street
/// scene along the bottom. Replaces every gradient banner in the app.
class HeroPanel extends StatelessWidget {
  const HeroPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(28),
    this.scene = false,
    this.radius,
    this.minHeight,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool scene;
  final double? radius;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = BorderRadius.circular(radius ?? p.radius);
    return ClipRRect(
      borderRadius: shape,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight ?? 0),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedClock(
                  builder: (context, time) => RepaintBoundary(
                    child: CustomPaint(
                      painter: HeroArtPainter(
                        palette: p,
                        time: time,
                        scene: scene,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// The theme's moving pattern over the hero colour, for filling a space that has no picture: a profile's default cover, a
/// banner. It is the same art [HeroPanel] draws, without the street scene.
class HeroBackdrop extends StatelessWidget {
  const HeroBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IgnorePointer(
      child: AnimatedClock(
        builder: (context, time) => RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: HeroArtPainter(palette: p, time: time, scene: false),
          ),
        ),
      ),
    );
  }
}
