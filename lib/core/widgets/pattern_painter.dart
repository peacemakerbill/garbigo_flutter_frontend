import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

extension PatternKindTiming on PatternKind {
  Duration get cycle {
    switch (this) {
      case PatternKind.embers:
        return const Duration(seconds: 16);
      case PatternKind.bubbles:
        return const Duration(seconds: 22);
      case PatternKind.currents:
        return const Duration(seconds: 20);
      default:
        return const Duration(seconds: 28);
    }
  }
}

class PatternPainter extends CustomPainter {
  PatternPainter({
    required this.palette,
    required this.animation,
  }) : super(repaint: animation);

  final GarbigoPalette palette;
  final Animation<double> animation;

  static const double _tau = math.pi * 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = animation.value;
    _paintBase(canvas, size, t);
    switch (palette.pattern) {
      case PatternKind.waves:
        _waves(canvas, size, t);
        break;
      case PatternKind.hexagons:
        _hexagons(canvas, size, t);
        break;
      case PatternKind.contours:
        _contours(canvas, size, t);
        break;
      case PatternKind.bubbles:
        _bubbles(canvas, size, t);
        break;
      case PatternKind.dunes:
        _dunes(canvas, size, t);
        break;
      case PatternKind.stars:
        _stars(canvas, size, t);
        break;
      case PatternKind.currents:
        _currents(canvas, size, t);
        break;
      case PatternKind.circuit:
        _circuit(canvas, size, t);
        break;
      case PatternKind.embers:
        _embers(canvas, size, t);
        break;
      case PatternKind.aurora:
        _aurora(canvas, size, t);
        break;
    }
  }

  void _paintBase(Canvas canvas, Size size, double t) {
    final rect = Offset.zero & size;
    final base = Paint()
      ..shader = LinearGradient(
        colors: [
          palette.backdropTop,
          palette.backdropMid,
          palette.backdropBottom,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawRect(rect, base);

    final reach = size.longestSide * 0.55;
    final orbitA = Offset(
      size.width * (0.28 + 0.12 * math.cos(_tau * t)),
      size.height * (0.30 + 0.10 * math.sin(_tau * t)),
    );
    final orbitB = Offset(
      size.width * (0.74 + 0.10 * math.sin(_tau * t + 1.7)),
      size.height * (0.72 + 0.09 * math.cos(_tau * t + 0.6)),
    );
    final glowStrength = palette.isDark ? 0.26 : 0.30;
    _glow(canvas, orbitA, reach, palette.primary, glowStrength);
    _glow(canvas, orbitB, reach * 0.9, palette.secondary, glowStrength * 0.9);
  }

  void _glow(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
  ) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [tint(color, opacity), tint(color, 0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  Path _wavePath(
    Size size, {
    required double baseY,
    required double amplitude,
    required double cycles,
    required double phase,
    double secondAmplitude = 0,
    double secondCycles = 2,
    bool close = true,
  }) {
    final path = Path();
    const step = 10.0;
    path.moveTo(0, baseY);
    for (double x = 0; x <= size.width + step; x += step) {
      final u = x / size.width;
      final y = baseY +
          amplitude * math.sin(_tau * (u * cycles) + phase) +
          secondAmplitude * math.sin(_tau * (u * secondCycles) - phase * 2);
      path.lineTo(x, y);
    }
    if (close) {
      path.lineTo(size.width + step, size.height);
      path.lineTo(0, size.height);
      path.close();
    }
    return path;
  }

  void _waves(Canvas canvas, Size size, double t) {
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (var i = 0; i < 7; i++) {
      final color = i.isEven ? palette.primary : palette.secondary;
      final direction = i.isEven ? 1.0 : -1.0;
      final phase = _tau * (direction * t * (1 + i % 3)) + i * 0.9;
      final baseY = size.height * (0.38 + i * 0.095);
      final amplitude = 14.0 + i * 5.0;
      final path = _wavePath(
        size,
        baseY: baseY,
        amplitude: amplitude,
        cycles: 1.2 + i * 0.15,
        phase: phase,
      );
      fill.color = tint(color, 0.07);
      canvas.drawPath(path, fill);
      line.color = tint(color, 0.28);
      canvas.drawPath(
        _wavePath(
          size,
          baseY: baseY,
          amplitude: amplitude,
          cycles: 1.2 + i * 0.15,
          phase: phase,
          close: false,
        ),
        line,
      );
    }
  }

  void _hexagons(Canvas canvas, Size size, double t) {
    const radius = 44.0;
    final colWidth = radius * 1.5;
    final rowHeight = math.sqrt(3) * radius;
    final shift = t * radius * 3;
    final cols = (size.width / colWidth).ceil() + 4;
    final rows = (size.height / rowHeight).ceil() + 3;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final fill = Paint()..style = PaintingStyle.fill;
    for (var c = -2; c < cols; c++) {
      for (var r = -1; r < rows; r++) {
        final cx = c * colWidth + shift;
        final cy = r * rowHeight + (c.isOdd ? rowHeight / 2 : 0);
        final wave = 0.5 + 0.5 * math.sin(_tau * (t * 2 + (c + r) * 0.06));
        final hot = wave > 0.86;
        final color = (c + r) % 3 == 0 ? palette.secondary : palette.primary;
        stroke.color = tint(color, 0.10 + 0.20 * wave);
        final path = Path();
        for (var k = 0; k < 6; k++) {
          final angle = math.pi / 3 * k;
          final px = cx + radius * 0.94 * math.cos(angle);
          final py = cy + radius * 0.94 * math.sin(angle);
          if (k == 0) {
            path.moveTo(px, py);
          } else {
            path.lineTo(px, py);
          }
        }
        path.close();
        if (hot) {
          fill.color = tint(palette.tertiary, 0.16);
          canvas.drawPath(path, fill);
        }
        canvas.drawPath(path, stroke);
      }
    }
  }

  void _contours(Canvas canvas, Size size, double t) {
    final centers = <Offset>[
      Offset(size.width * 0.18, size.height * 0.28),
      Offset(size.width * 0.82, size.height * 0.72),
      Offset(size.width * 0.55, size.height * 0.10),
    ];
    final maxRadius = size.longestSide * 0.7;
    const spacing = 46.0;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var ci = 0; ci < centers.length; ci++) {
      final center = centers[ci];
      final color = ci == 1 ? palette.tertiary : palette.primary;
      final count = (maxRadius / spacing).ceil() + 1;
      for (var k = 0; k < count; k++) {
        final radius = (k + t) * spacing;
        if (radius > maxRadius) continue;
        final fade = 1 - radius / maxRadius;
        stroke.color = tint(color, 0.05 + 0.26 * fade);
        final path = Path();
        const points = 96;
        for (var i = 0; i <= points; i++) {
          final angle = _tau * i / points;
          final wobble = 1 +
              0.035 * math.sin(angle * 3 + _tau * t + ci) +
              0.02 * math.sin(angle * 5 - _tau * t);
          final px = center.dx + radius * wobble * math.cos(angle);
          final py = center.dy + radius * wobble * math.sin(angle);
          if (i == 0) {
            path.moveTo(px, py);
          } else {
            path.lineTo(px, py);
          }
        }
        path.close();
        canvas.drawPath(path, stroke);
      }
    }
  }

  void _bubbles(Canvas canvas, Size size, double t) {
    final random = math.Random(11);
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i < 34; i++) {
      final baseX = random.nextDouble() * size.width;
      final radius = 10 + random.nextDouble() * 42;
      final phase = random.nextDouble();
      final speed = 1 + random.nextInt(2);
      final sway = 10 + random.nextDouble() * 26;
      final progress = (t * speed + phase) % 1;
      final y = size.height + radius - progress * (size.height + radius * 2);
      final x = baseX + sway * math.sin(_tau * (t * speed + phase) * 2);
      final color = i % 3 == 0
          ? palette.tertiary
          : (i % 3 == 1 ? palette.primary : palette.secondary);
      fill.color = tint(color, 0.08);
      stroke.color = tint(color, 0.30);
      canvas.drawCircle(Offset(x, y), radius, fill);
      canvas.drawCircle(Offset(x, y), radius, stroke);
      final shine = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = tint(Colors.white, 0.55);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, y), radius: radius * 0.68),
        math.pi * 1.1,
        math.pi * 0.35,
        false,
        shine,
      );
    }
  }

  void _dunes(Canvas canvas, Size size, double t) {
    final sunCenter = Offset(size.width * 0.80, size.height * 0.20);
    final pulse = 0.5 + 0.5 * math.sin(_tau * t);
    final sunRadius = size.shortestSide * (0.20 + 0.02 * pulse);
    _glow(canvas, sunCenter, sunRadius * 2.4, palette.secondary, 0.34);
    final sun = Paint()..color = tint(palette.secondary, 0.55);
    canvas.drawCircle(sunCenter, sunRadius * 0.62, sun);

    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (var i = 0; i < 5; i++) {
      final phase = _tau * t * (i.isEven ? 1 : -1) + i * 1.3;
      final baseY = size.height * (0.50 + i * 0.12);
      final color = i % 2 == 0 ? palette.primary : palette.tertiary;
      final path = _wavePath(
        size,
        baseY: baseY,
        amplitude: 34.0 - i * 3,
        cycles: 0.9 + i * 0.12,
        phase: phase,
        secondAmplitude: 12,
        secondCycles: 2.4,
      );
      fill.color = tint(color, 0.10 + i * 0.015);
      canvas.drawPath(path, fill);
      line.color = tint(color, 0.22);
      canvas.drawPath(
        _wavePath(
          size,
          baseY: baseY,
          amplitude: 34.0 - i * 3,
          cycles: 0.9 + i * 0.12,
          phase: phase,
          secondAmplitude: 12,
          secondCycles: 2.4,
          close: false,
        ),
        line,
      );
    }
  }

  void _stars(Canvas canvas, Size size, double t) {
    final random = math.Random(5);
    final points = <Offset>[];
    final dot = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 90; i++) {
      final bx = random.nextDouble() * size.width;
      final by = random.nextDouble() * size.height;
      final phase = random.nextDouble();
      final speed = 1 + random.nextInt(3);
      final radius = 0.8 + random.nextDouble() * 2.2;
      final dx = 6 * math.sin(_tau * (t + phase));
      final dy = 6 * math.cos(_tau * (t + phase));
      final position = Offset(bx + dx, by + dy);
      final twinkle = 0.5 + 0.5 * math.sin(_tau * (t * speed + phase));
      final color = i % 4 == 0
          ? palette.secondary
          : (i % 4 == 1 ? palette.tertiary : palette.textStrong);
      dot.color = tint(color, 0.25 + 0.65 * twinkle);
      canvas.drawCircle(position, radius * (0.8 + 0.5 * twinkle), dot);
      if (i < 46) points.add(position);
    }
    final link = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var a = 0; a < points.length; a++) {
      for (var b = a + 1; b < points.length; b++) {
        final distance = (points[a] - points[b]).distance;
        if (distance < 130) {
          link.color = tint(palette.primary, 0.22 * (1 - distance / 130));
          canvas.drawLine(points[a], points[b], link);
        }
      }
    }
    final window = 0.14;
    if (t < window) {
      final p = t / window;
      final start = Offset(size.width * (0.15 + 0.5 * p), size.height * (0.05 + 0.25 * p));
      final tail = Offset(start.dx - 90, start.dy - 40);
      final streak = Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [tint(palette.textStrong, 0.9), tint(palette.textStrong, 0)],
        ).createShader(Rect.fromPoints(start, tail));
      canvas.drawLine(start, tail, streak);
    }
  }

  void _currents(Canvas canvas, Size size, double t) {
    const lines = 18;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final dot = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < lines; i++) {
      final baseY = size.height * (i + 0.5) / lines;
      final color = i % 3 == 0 ? palette.tertiary : palette.primary;
      final cycles = 1.0 + (i % 4) * 0.35;
      final phase = _tau * t * (1 + i % 2) + i * 0.7;
      final path = _wavePath(
        size,
        baseY: baseY,
        amplitude: 26,
        cycles: cycles,
        phase: phase,
        close: false,
      );
      stroke.color = tint(color, 0.13);
      canvas.drawPath(path, stroke);
      final travel = (t * (1 + i % 3) + i * 0.137) % 1;
      final x = travel * size.width;
      final u = x / size.width;
      final y = baseY + 26 * math.sin(_tau * (u * cycles) + phase);
      dot.color = tint(color, 0.65);
      canvas.drawCircle(Offset(x, y), 2.6, dot);
      dot.color = tint(color, 0.18);
      canvas.drawCircle(Offset(x, y), 7, dot);
    }
  }

  void _circuit(Canvas canvas, Size size, double t) {
    const grid = 64.0;
    final random = math.Random(21);
    final cols = (size.width / grid).ceil() + 1;
    final rows = (size.height / grid).ceil() + 1;
    final trace = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = tint(palette.primary, 0.16);
    final node = Paint()..style = PaintingStyle.fill;
    final pulse = Paint()..style = PaintingStyle.fill;
    for (var c = 0; c < cols; c++) {
      for (var r = 0; r < rows; r++) {
        final origin = Offset(c * grid, r * grid);
        final roll = random.nextDouble();
        final flag = random.nextDouble();
        final phase = random.nextDouble();
        final speed = 1 + random.nextInt(2);
        Offset? target;
        if (roll < 0.34) {
          target = origin + const Offset(grid, 0);
        } else if (roll < 0.62) {
          target = origin + const Offset(0, grid);
        }
        node.color = tint(palette.primary, 0.30);
        canvas.drawCircle(origin, 2.4, node);
        if (target == null) continue;
        canvas.drawLine(origin, target, trace);
        if (flag < 0.42) {
          final p = (t * speed + phase) % 1;
          final position = Offset.lerp(origin, target, p)!;
          pulse.color = tint(palette.secondary, 0.22);
          canvas.drawCircle(position, 8, pulse);
          pulse.color = tint(palette.primary, 0.95);
          canvas.drawCircle(position, 2.8, pulse);
        }
      }
    }
  }

  void _embers(Canvas canvas, Size size, double t) {
    final heat = 0.5 + 0.5 * math.sin(_tau * t);
    final rect = Rect.fromLTWH(0, size.height * 0.55, size.width, size.height * 0.45);
    final floor = Paint()
      ..shader = LinearGradient(
        colors: [
          tint(palette.tertiary, 0),
          tint(palette.primary, 0.20 + 0.10 * heat),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(rect);
    canvas.drawRect(rect, floor);

    final random = math.Random(3);
    final dot = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 70; i++) {
      final baseX = random.nextDouble() * size.width;
      final radius = 1.6 + random.nextDouble() * 3.4;
      final phase = random.nextDouble();
      final speed = 1 + random.nextInt(2);
      final sway = 14 + random.nextDouble() * 34;
      final progress = (t * speed + phase) % 1;
      final y = size.height + 10 - progress * (size.height + 20);
      final x = baseX + sway * math.sin(_tau * (progress * 2 + phase));
      final life = 1 - progress;
      final color = i % 3 == 0
          ? palette.secondary
          : (i % 3 == 1 ? palette.primary : palette.tertiary);
      dot.color = tint(color, 0.14 * life);
      canvas.drawCircle(Offset(x, y), radius * 4, dot);
      dot.color = tint(color, 0.85 * life);
      canvas.drawCircle(Offset(x, y), radius * (0.5 + life), dot);
    }
  }

  void _aurora(Canvas canvas, Size size, double t) {
    final random = math.Random(9);
    final dot = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 50; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height * 0.7;
      final phase = random.nextDouble();
      final twinkle = 0.5 + 0.5 * math.sin(_tau * (t * 2 + phase));
      dot.color = tint(palette.textStrong, 0.12 + 0.35 * twinkle);
      canvas.drawCircle(Offset(x, y), 1.2, dot);
    }
    final colors = [
      palette.primary,
      palette.secondary,
      palette.tertiary,
      palette.primary,
    ];
    for (var i = 0; i < colors.length; i++) {
      final phase = _tau * t * (i.isEven ? 1 : -1) + i * 1.4;
      final baseY = size.height * (0.20 + i * 0.09);
      final top = _wavePath(
        size,
        baseY: baseY,
        amplitude: 42,
        cycles: 1.1 + i * 0.2,
        phase: phase,
        secondAmplitude: 16,
        secondCycles: 2.3,
        close: false,
      );
      final ribbon = Path.from(top);
      const step = 10.0;
      for (double x = size.width + step; x >= 0; x -= step) {
        final u = x / size.width;
        final y = baseY +
            210 +
            48 * math.sin(_tau * (u * (1.0 + i * 0.15)) + phase * 0.7);
        ribbon.lineTo(x, y);
      }
      ribbon.close();
      final bounds = Rect.fromLTWH(0, baseY - 60, size.width, 340);
      final paint = Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          colors: [
            tint(colors[i], 0.0),
            tint(colors[i], 0.22),
            tint(colors[i], 0.0),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(bounds);
      canvas.drawPath(ribbon, paint);
    }
  }

  @override
  bool shouldRepaint(covariant PatternPainter oldDelegate) {
    return oldDelegate.palette.id != palette.id ||
        oldDelegate.animation != animation;
  }
}
