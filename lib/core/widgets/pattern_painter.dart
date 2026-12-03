import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// Colours and density handed to every texture.
class PatternColors {
  const PatternColors({
    required this.ink,
    required this.accent,
    required this.accent2,
    required this.accent3,
    this.s = 1,
  });

  final Color ink;
  final Color accent;
  final Color accent2;
  final Color accent3;

  /// Density scale. Larger screens get slightly larger cells so the texture keeps its character.
  final double s;

  /// The same colours at a different density, used for small previews.
  PatternColors scaled(double factor) => PatternColors(
        ink: ink,
        accent: accent,
        accent2: accent2,
        accent3: accent3,
        s: s * factor,
      );

  static PatternColors forPage(GarbigoPalette p, Size size) {
    return PatternColors(
      ink: p.textStrong,
      accent: p.primary,
      accent2: p.secondary,
      accent3: p.tertiary,
      s: densityFor(size),
    );
  }

  /// For drawing on the solid hero colour.
  static PatternColors forHero(GarbigoPalette p, Size size) {
    return PatternColors(
      ink: p.onHero,
      accent: p.secondary,
      accent2: p.primary,
      accent3: p.tertiary,
      s: densityFor(size),
    );
  }

  static double densityFor(Size size) {
    final longest = math.max(size.width, size.height);
    return (longest / 1100).clamp(0.7, 1.4).toDouble();
  }
}

double _fract(double x) => x - x.floorToDouble();
double _hash(num n) => _fract(math.sin(n * 127.1 + 311.7) * 43758.5453);
double _hash2(double x, double y) =>
    _fract(math.sin(x * 127.1 + y * 311.7) * 43758.5453);
double _smooth(double t) => t * t * (3 - 2 * t);

double _vnoise(double x, double y) {
  final ix = x.floorToDouble();
  final iy = y.floorToDouble();
  final fx = _smooth(x - ix);
  final fy = _smooth(y - iy);
  final a = _hash2(ix, iy);
  final b = _hash2(ix + 1, iy);
  final c = _hash2(ix, iy + 1);
  final d = _hash2(ix + 1, iy + 1);
  return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
}

double _fbm(double x, double y) {
  return _vnoise(x, y) * 0.55 +
      _vnoise(x * 2.03 + 5.2, y * 2.03 + 1.3) * 0.30 +
      _vnoise(x * 4.1 + 9.1, y * 4.1 + 3.7) * 0.15;
}

/// A small helper around one reusable Paint.
class Pen {
  final Paint _paint = Paint()..isAntiAlias = true;

  void stroke(Canvas c, Path path, Color color, double width,
      {StrokeCap cap = StrokeCap.round}) {
    _paint
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = width
      ..strokeCap = cap
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(path, _paint);
  }

  void fill(Canvas c, Path path, Color color) {
    _paint
      ..style = PaintingStyle.fill
      ..color = color;
    c.drawPath(path, _paint);
  }

  void line(Canvas c, double x1, double y1, double x2, double y2, Color color,
      double width) {
    _paint
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(x1, y1), Offset(x2, y2), _paint);
  }

  void dot(Canvas c, double x, double y, double r, Color color) {
    _paint
      ..style = PaintingStyle.fill
      ..color = color;
    c.drawCircle(Offset(x, y), r, _paint);
  }

  void ring(Canvas c, double x, double y, double r, Color color, double width) {
    _paint
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = width;
    c.drawCircle(Offset(x, y), r, _paint);
  }

  void arc(Canvas c, double x, double y, double r, double start, double sweep,
      Color color, double width) {
    _paint
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), start, sweep,
        false, _paint);
  }

  void rrect(Canvas c, double x, double y, double w, double h, double r,
      Color color) {
    _paint
      ..style = PaintingStyle.fill
      ..color = color;
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        _paint);
  }

  void rect(Canvas c, double x, double y, double w, double h, Color color) {
    _paint
      ..style = PaintingStyle.fill
      ..color = color;
    c.drawRect(Rect.fromLTWH(x, y, w, h), _paint);
  }
}

/// Paints the animated texture of a palette. [time] is a running clock in seconds that never wraps, so no pattern
/// ever jumps.
class PatternPainter extends CustomPainter {
  PatternPainter({
    required this.kind,
    required this.colors,
    required this.time,
    this.fillColor,
  }) : super(repaint: time);

  final PatternKind kind;
  final PatternColors colors;
  final ValueListenable<double> time;

  /// Optional flat colour laid down first.
  final Color? fillColor;

  final Pen _pen = Pen();
  _CircuitCache? _circuit;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (fillColor != null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = fillColor!);
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final t = time.value;
    final w = size.width;
    final h = size.height;
    switch (kind) {
      case PatternKind.waves:
        _waves(canvas, w, h, t);
        break;
      case PatternKind.hexagons:
        _hexagons(canvas, w, h, t);
        break;
      case PatternKind.contours:
        _contours(canvas, w, h, t);
        break;
      case PatternKind.bubbles:
        _bubbles(canvas, w, h, t);
        break;
      case PatternKind.dunes:
        _dunes(canvas, w, h, t);
        break;
      case PatternKind.stars:
        _stars(canvas, w, h, t);
        break;
      case PatternKind.currents:
        _currents(canvas, w, h, t);
        break;
      case PatternKind.circuit:
        _circuitBoard(canvas, w, h, t);
        break;
      case PatternKind.embers:
        _embers(canvas, w, h, t);
        break;
      case PatternKind.aurora:
        _aurora(canvas, w, h, t);
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PatternPainter old) {
    return old.kind != kind ||
        old.colors.ink != colors.ink ||
        old.colors.accent != colors.accent ||
        old.colors.s != colors.s ||
        old.fillColor != fillColor;
  }

  // ---------------------------------------------------------------- waves
  void _waves(Canvas c, double w, double h, double t) {
    final k = colors;
    final gap = 13 * k.s;
    final n = (h / gap).ceil() + 4;
    for (var i = 0; i < n; i++) {
      final base = i * gap - gap * 2;
      final depth = i / n;
      final amp = (7 + 22 * depth) * k.s;
      final path = Path();
      var first = true;
      for (double x = -12; x <= w + 12; x += 10) {
        final y = base +
            amp *
                (math.sin(x * 0.0062 / k.s + t * 0.32 + i * 0.34) +
                    0.55 * math.sin(x * 0.0141 / k.s - t * 0.21 + i * 0.17 + 1.3));
        if (first) {
          path.moveTo(x, y);
          first = false;
        } else {
          path.lineTo(x, y);
        }
      }
      final heavy = i % 6 == 0;
      _pen.stroke(
        c,
        path,
        heavy
            ? tint(k.accent, 0.20 + 0.22 * depth)
            : tint(k.ink, 0.05 + 0.15 * depth),
        heavy ? 1.5 : 1,
      );
    }
  }

  // ------------------------------------------------------------ hexagons
  Path _hex(double cx, double cy, double r) {
    final path = Path();
    for (var a = 0; a < 6; a++) {
      final an = math.pi / 3 * a;
      final x = cx + r * math.cos(an);
      final y = cy + r * math.sin(an);
      if (a == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  void _hexagons(Canvas c, double w, double h, double t) {
    final k = colors;
    final r = 34 * k.s;
    final cw = r * 2;
    final ch = math.sqrt(3) * r;
    final ox = w * (0.5 + 0.32 * math.sin(t * 0.13));
    final oy = h * (0.5 + 0.30 * math.sin(t * 0.17 + 1));
    final cols = (w / (cw * 0.75)).ceil() + 2;
    final rows = (h / ch).ceil() + 2;
    for (var i = -1; i < cols; i++) {
      for (var j = -1; j < rows; j++) {
        final cx = i * cw * 0.75;
        final cy = j * ch + (i.isOdd ? ch / 2 : 0);
        final d = math.sqrt((cx - ox) * (cx - ox) + (cy - oy) * (cy - oy));
        final v = 0.5 + 0.5 * math.sin(d * 0.011 / k.s - t * 0.9);
        final outer = _hex(cx, cy, r * 0.94);
        if (v > 0.82) {
          _pen.fill(c, outer, tint(k.accent, 0.10 * (v - 0.82) / 0.18));
        }
        _pen.stroke(c, outer, tint(k.ink, 0.06 + 0.13 * v * v), 1);
        if (v > 0.62) {
          _pen.stroke(c, _hex(cx, cy, r * 0.56),
              tint(k.accent, 0.45 * (v - 0.62) / 0.38), 1.2);
        }
      }
    }
  }

  // ------------------------------------------------------------ contours
  void _contours(Canvas c, double w, double h, double t) {
    final k = colors;
    final cell = 20 * k.s;
    final nx = (w / cell).ceil() + 2;
    final ny = (h / cell).ceil() + 2;
    final f = List<double>.filled(nx * ny, 0);
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++) {
        f[j * nx + i] = _fbm(i * cell * 0.0032 / k.s + t * 0.018,
            j * cell * 0.0032 / k.s - t * 0.012 + 3.1);
      }
    }
    for (var level = 0; level < 11; level++) {
      final lv = 0.28 + level * 0.04;
      final path = Path();
      for (var j = 0; j < ny - 1; j++) {
        for (var i = 0; i < nx - 1; i++) {
          final a = f[j * nx + i];
          final b = f[j * nx + i + 1];
          final cc = f[(j + 1) * nx + i + 1];
          final d = f[(j + 1) * nx + i];
          final m = (a > lv ? 8 : 0) |
              (b > lv ? 4 : 0) |
              (cc > lv ? 2 : 0) |
              (d > lv ? 1 : 0);
          if (m == 0 || m == 15) continue;
          final x = i * cell;
          final y = j * cell;
          final top = Offset(x + cell * ((lv - a) / (b - a)), y);
          final right = Offset(x + cell, y + cell * ((lv - b) / (cc - b)));
          final bot = Offset(x + cell * ((lv - d) / (cc - d)), y + cell);
          final left = Offset(x, y + cell * ((lv - a) / (d - a)));
          void seg(Offset p, Offset q) {
            path.moveTo(p.dx, p.dy);
            path.lineTo(q.dx, q.dy);
          }

          switch (m) {
            case 1:
            case 14:
              seg(left, bot);
              break;
            case 2:
            case 13:
              seg(bot, right);
              break;
            case 3:
            case 12:
              seg(left, right);
              break;
            case 4:
            case 11:
              seg(top, right);
              break;
            case 5:
              seg(left, top);
              seg(bot, right);
              break;
            case 6:
            case 9:
              seg(top, bot);
              break;
            case 7:
            case 8:
              seg(left, top);
              break;
            case 10:
              seg(top, right);
              seg(left, bot);
              break;
          }
        }
      }
      final major = level % 3 == 0;
      _pen.stroke(c, path, major ? tint(k.accent, 0.34) : tint(k.ink, 0.12),
          major ? 1.4 : 1);
    }
  }

  // ------------------------------------------------------------- bubbles
  void _bubbles(Canvas c, double w, double h, double t) {
    final k = colors;
    for (var i = 0; i < 30; i++) {
      final r = (7 + _hash(i + 1) * 40) * k.s;
      final sp = (12 + _hash(i + 40) * 26) * k.s;
      final span = h + r * 2 + 40;
      final y = h + r - ((t * sp + _hash(i + 80) * span) % span);
      final x = _hash(i + 120) * w +
          math.sin(t * 0.55 + i) * (10 + _hash(i + 7) * 14);
      final near = r > 30;
      _pen.dot(c, x, y, r, tint(k.accent, 0.035));
      _pen.ring(c, x, y, r, near ? tint(k.accent, 0.30) : tint(k.ink, 0.16),
          near ? 1.5 : 1);
      _pen.arc(c, x, y, r * 0.72, math.pi * 1.12, math.pi * 0.33,
          tint(k.accent2, 0.42), 1.4);
      if (r > 18) {
        _pen.dot(c, x + r * 0.35, y + r * 0.35, 1.6, tint(k.accent2, 0.45));
      }
    }
  }

  // --------------------------------------------------------------- dunes
  void _dunes(Canvas c, double w, double h, double t) {
    final k = colors;
    final sx = w * 0.78;
    final sy = h * 0.24;
    for (var i = 0; i < 6; i++) {
      _pen.ring(c, sx, sy, (26 + i * 16 + 3 * math.sin(t * 0.5 + i)) * k.s,
          tint(k.accent2, 0.34 - i * 0.045), i == 0 ? 2 : 1);
    }
    for (var layer = 0; layer < 6; layer++) {
      final base = h * (0.42 + layer * 0.105);
      final a = (18 + layer * 8) * k.s;
      final ph = layer * 1.7;
      double yAt(double x) =>
          base +
          a *
              (math.sin(x * 0.0045 / k.s + ph + t * 0.05 * (1 + layer * 0.2)) +
                  0.5 * math.sin(x * 0.011 / k.s + ph * 2 - t * 0.04) +
                  0.2 * math.sin(x * 0.027 / k.s + t * 0.1));
      final ridge = Path();
      var first = true;
      for (double x = -5; x <= w + 5; x += 8) {
        final y = yAt(x);
        if (first) {
          ridge.moveTo(x, y);
          first = false;
        } else {
          ridge.lineTo(x, y);
        }
      }
      final body = Path.from(ridge)
        ..lineTo(w + 5, h + 5)
        ..lineTo(-5, h + 5)
        ..close();
      _pen.fill(c, body, tint(k.accent, 0.045 + 0.012 * layer));
      _pen.stroke(c, ridge, tint(k.ink, 0.18 + 0.03 * layer), 1.2);
      for (var r = 1; r <= 3; r++) {
        final rip = Path();
        var f2 = true;
        for (double x = -5; x <= w + 5; x += 8) {
          final y = yAt(x) + r * 9 * k.s + 2 * math.sin(x * 0.05 + t * 0.4 + r);
          if (f2) {
            rip.moveTo(x, y);
            f2 = false;
          } else {
            rip.lineTo(x, y);
          }
        }
        _pen.stroke(c, rip, tint(k.ink, 0.06), 1);
      }
    }
  }

  // --------------------------------------------------------------- stars
  void _stars(Canvas c, double w, double h, double t) {
    final k = colors;
    final n = math.min(150, (w * h / 3600).floor());
    final link = 105 * k.s;
    final xs = List<double>.filled(n, 0);
    final ys = List<double>.filled(n, 0);
    final hs = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final vx = (_hash(i + 3) - 0.5) * 9;
      final vy = (_hash(i + 9) - 0.5) * 6;
      xs[i] = (_hash(i + 21) * w + vx * t) % w;
      ys[i] = (_hash(i + 55) * h + vy * t) % h;
      hs[i] = _hash(i + 71);
    }
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        final dx = xs[i] - xs[j];
        final dy = ys[i] - ys[j];
        final d = math.sqrt(dx * dx + dy * dy);
        if (d < link) {
          _pen.line(c, xs[i], ys[i], xs[j], ys[j],
              tint(k.ink, 0.42 * (1 - d / link)), 1);
        }
      }
    }
    for (var i = 0; i < n; i++) {
      final hh = hs[i];
      final tw = 0.5 + 0.5 * math.sin(t * (0.6 + hh * 1.4) + hh * 20);
      final r = (0.9 + hh * 1.6) * k.s;
      _pen.dot(c, xs[i], ys[i], r,
          tint(hh > 0.82 ? k.accent : k.ink, 0.35 + 0.55 * tw));
      if (hh > 0.9) {
        final s = (7 + 5 * tw) * k.s;
        _pen.line(c, xs[i] - s, ys[i], xs[i] + s, ys[i], tint(k.accent, 0.5), 1);
        _pen.line(c, xs[i], ys[i] - s, xs[i], ys[i] + s, tint(k.accent, 0.5), 1);
      }
    }
  }

  // ------------------------------------------------------------ currents
  void _currents(Canvas c, double w, double h, double t) {
    final k = colors;
    final g = 24 * k.s;
    for (double y = g / 2; y < h + g; y += g) {
      for (double x = g / 2; x < w + g; x += g) {
        final n = _fbm(x * 0.0024 / k.s + t * 0.02, y * 0.0024 / k.s - t * 0.015);
        final an = n * math.pi * 4.2;
        final band = ((x * 0.8 + y * 0.45 - t * 70 * k.s) % 900);
        final hot = band < 110 ? 1 - band / 110 : 0.0;
        final len = (10 + 8 * n + hot * 6) * k.s;
        final dx = math.cos(an) * len * 0.5;
        final dy = math.sin(an) * len * 0.5;
        if (hot > 0.05) {
          _pen.line(c, x - dx, y - dy, x + dx, y + dy,
              tint(k.accent, 0.20 + 0.55 * hot), 1.6);
        } else {
          _pen.line(c, x - dx, y - dy, x + dx, y + dy,
              tint(k.ink, 0.10 + 0.14 * n), 1.2);
        }
      }
    }
  }

  // ------------------------------------------------------------- circuit
  void _circuitBoard(Canvas c, double w, double h, double t) {
    final k = colors;
    final key = '${w.round()}x${h.round()}x${k.s.toStringAsFixed(2)}';
    var cache = _circuit;
    if (cache == null || cache.key != key) {
      cache = _CircuitCache.build(key, w, h, k.s);
      _circuit = cache;
    }
    for (final tr in cache.traces) {
      if (tr.total < 1) continue;
      _pen.stroke(c, tr.path, tint(k.ink, 0.14), 1.3);
      _pen.ring(c, tr.pts.first.dx, tr.pts.first.dy, 3.2 * k.s,
          tint(k.ink, 0.30), 1.2);
      _pen.ring(c, tr.pts.last.dx, tr.pts.last.dy, 3.2 * k.s,
          tint(k.ink, 0.30), 1.2);
      final d = (t * tr.speed + tr.offset) % (tr.total + 90 * k.s);
      if (d < tr.total) {
        final p = tr.pointAt(d);
        final q = tr.pointAt(math.max(0.0, d - 22 * k.s));
        _pen.line(c, q.dx, q.dy, p.dx, p.dy, tint(k.accent, 0.55), 2);
        _pen.dot(c, p.dx, p.dy, 2.6 * k.s, tint(k.accent, 0.95));
      }
    }
  }

  // -------------------------------------------------------------- embers
  void _embers(Canvas c, double w, double h, double t) {
    final k = colors;
    final g = 30 * k.s;
    for (double y = g / 2; y < h + g; y += g) {
      for (double x = g / 2; x < w + g; x += g) {
        final wave = 0.5 + 0.5 * math.sin(t * 0.7 - y * 0.012 + x * 0.004);
        final a = 0.05 + 0.20 * wave * (0.35 + 0.65 * (y / h));
        _pen.dot(c, x, y, 1.1 * k.s, tint(k.ink, a));
      }
    }
    for (var i = 0; i < 70; i++) {
      final life = 8 + _hash(i + 1) * 9;
      final ph = ((t + _hash(i + 30) * life) % life) / life;
      final bx = _hash(i + 60) * w;
      final sway = (14 + _hash(i) * 24) * k.s;
      final rise = h * (0.5 + _hash(i + 90) * 0.6);
      double posX(double p) => bx + math.sin(p * 9 + i * 2.1) * sway * p;
      double posY(double p) => h * 1.04 - p * rise;
      final sz = (0.9 + _hash(i + 120) * 1.7) * k.s;
      final a = math.sin(math.pi * ph);
      final pick = _hash(i + 150);
      final col = pick < 0.55 ? k.accent : (pick < 0.8 ? k.accent2 : k.accent3);
      final trail = Path();
      const steps = 10;
      const span = 0.16;
      for (var q = 0; q <= steps; q++) {
        final p = math.max(0.0, ph - span * (q / steps));
        if (q == 0) {
          trail.moveTo(posX(p), posY(p));
        } else {
          trail.lineTo(posX(p), posY(p));
        }
      }
      _pen.stroke(c, trail, tint(col, a * 0.26), 1);
      _pen.dot(c, posX(ph), posY(ph), sz, tint(col, math.min(1.0, a * 1.1)));
      if (sz > 2.2) {
        _pen.ring(c, posX(ph), posY(ph), sz * 2.6, tint(col, a * 0.18), 1);
      }
    }
  }

  // -------------------------------------------------------------- aurora
  void _aurora(Canvas c, double w, double h, double t) {
    final k = colors;
    for (var s = 0; s < 30; s++) {
      final x = _hash(s + 5) * w;
      final y = _hash(s + 50) * h * 0.6;
      final tw = 0.5 + 0.5 * math.sin(t * (0.5 + _hash(s) * 1.2) + s);
      _pen.rect(c, x, y, 1.4, 1.4, tint(k.ink, 0.12 + 0.35 * tw));
    }
    final cols = <Color>[k.accent, k.accent2, k.accent3];
    const alphas = <double>[0.50, 0.32, 0.18, 0.08];
    for (var r = 0; r < 3; r++) {
      final baseY = h * (0.22 + 0.14 * r);
      for (var seg = 0; seg < 4; seg++) {
        final path = Path();
        for (double x = 0; x <= w; x += 5 * k.s) {
          final top = baseY +
              34 * math.sin(x * 0.0036 / k.s + t * 0.17 + r * 2.1) +
              18 * math.sin(x * 0.0102 / k.s - t * 0.26 + r);
          final len = (70 +
                  70 * (0.5 + 0.5 * math.sin(x * 0.0055 / k.s + t * 0.22 + r * 1.4)) +
                  30 * _vnoise(x * 0.01, t * 0.2 + r)) *
              k.s;
          final segLen = len / 4;
          path.moveTo(x, top + segLen * seg);
          path.lineTo(x, top + segLen * (seg + 1));
        }
        _pen.stroke(c, path, tint(cols[r], alphas[seg] * (r == 0 ? 1 : 0.8)),
            2 * k.s,
            cap: StrokeCap.butt);
      }
    }
  }
}

class _Trace {
  _Trace(this.pts, this.lens, this.total, this.speed, this.offset)
      : path = _pathOf(pts);

  final List<Offset> pts;
  final List<double> lens;
  final double total;
  final double speed;
  final double offset;
  final Path path;

  static Path _pathOf(List<Offset> pts) {
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      if (i == 0) {
        path.moveTo(pts[i].dx, pts[i].dy);
      } else {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
    }
    return path;
  }

  Offset pointAt(double d) {
    for (var q = 1; q < pts.length; q++) {
      if (d <= lens[q]) {
        final span = math.max(0.001, lens[q] - lens[q - 1]);
        final f = (d - lens[q - 1]) / span;
        return Offset(
          pts[q - 1].dx + (pts[q].dx - pts[q - 1].dx) * f,
          pts[q - 1].dy + (pts[q].dy - pts[q - 1].dy) * f,
        );
      }
    }
    return pts.last;
  }
}

class _CircuitCache {
  _CircuitCache(this.key, this.traces);

  final String key;
  final List<_Trace> traces;

  static _CircuitCache build(String key, double w, double h, double s) {
    final g = 38 * s;
    final cols = (w / g).floor();
    final rows = (h / g).floor();
    const dirs = <List<int>>[
      [1, 0],
      [1, 1],
      [0, 1],
      [-1, 1],
      [-1, 0],
      [-1, -1],
      [0, -1],
      [1, -1],
    ];
    final traces = <_Trace>[];
    final count = (cols * rows / 6.5).floor();
    for (var i = 0; i < count; i++) {
      var cx = (_hash(i * 3 + 1) * cols).floor();
      var cy = (_hash(i * 3 + 2) * rows).floor();
      var d = (_hash(i * 3 + 3) * 8).floor();
      final pts = <Offset>[Offset(cx * g, cy * g)];
      final segs = 3 + (_hash(i + 400) * 6).floor();
      for (var sg = 0; sg < segs; sg++) {
        final turn = _hash(i * 17 + sg * 5);
        d = (d + (turn < 0.34 ? 7 : (turn < 0.68 ? 1 : 0))) % 8;
        final len = 1 + (_hash(i * 13 + sg * 7 + 1) * 4).floor();
        for (var q = 0; q < len; q++) {
          final nx = cx + dirs[d][0];
          final ny = cy + dirs[d][1];
          if (nx < 0 || ny < 0 || nx > cols || ny > rows) break;
          cx = nx;
          cy = ny;
        }
        pts.add(Offset(cx * g, cy * g));
      }
      final lens = <double>[0];
      for (var q = 1; q < pts.length; q++) {
        lens.add(lens[q - 1] + (pts[q] - pts[q - 1]).distance);
      }
      traces.add(_Trace(
        pts,
        lens,
        lens.last,
        (40 + _hash(i + 900) * 70) * s,
        _hash(i + 1300) * 1000,
      ));
    }
    return _CircuitCache(key, traces);
  }
}
