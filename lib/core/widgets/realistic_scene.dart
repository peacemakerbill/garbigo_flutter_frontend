import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/clock.dart';

/// A living street, drawn in code so it needs no image files. It follows the real time of day (a sunrise, blue
/// midday, a red sunset, a night with stars, a moon and lit windows), and everything moves: clouds drift, birds fly,
/// trees sway, windows flicker, street lamps hum, smart bins blink their fill level, and a Garbigo truck drives past
/// with turning wheels, a flashing beacon and exhaust. It is the backdrop of the sign in and sign up screens.
class RealisticScene extends StatelessWidget {
  const RealisticScene({
    super.key,
    required this.brand,
    this.hour,
  });

  /// Colour of the truck, normally the app's primary colour.
  final Color brand;

  /// Fixed time of day in hours (0 to 24). Leave empty to follow the clock of the device.
  final double? hour;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedClock(
        stillAt: 9.0,
        builder: (context, time) => RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: StreetScenePainter(time: time, brand: brand, hour: hour),
          ),
        ),
      ),
    );
  }
}

class _SkyStop {
  const _SkyStop(this.h, this.top, this.mid, this.hor, this.night);
  final double h;
  final int top;
  final int mid;
  final int hor;
  final double night;
}

const List<_SkyStop> _skyStops = <_SkyStop>[
  _SkyStop(0, 0x040A18, 0x0A1A30, 0x14304A, 1.0),
  _SkyStop(4.8, 0x07122A, 0x16264A, 0x2A3F63, 1.0),
  _SkyStop(5.8, 0x1B2D55, 0x7A5A78, 0xE08A66, 0.55),
  _SkyStop(6.8, 0x3F78BE, 0xE9AE86, 0xFFD9A0, 0.1),
  _SkyStop(9, 0x2F80D6, 0x82BDEA, 0xD2EAF8, 0.0),
  _SkyStop(15, 0x2F80D6, 0x82BDEA, 0xD2EAF8, 0.0),
  _SkyStop(17.4, 0x3F73B8, 0xF0AE72, 0xFFD596, 0.05),
  _SkyStop(18.5, 0x22346A, 0xCC5E7C, 0xFF9858, 0.35),
  _SkyStop(19.5, 0x0C1832, 0x2A3C68, 0x70506E, 0.8),
  _SkyStop(20.8, 0x040A18, 0x0A1A30, 0x14304A, 1.0),
  _SkyStop(24, 0x040A18, 0x0A1A30, 0x14304A, 1.0),
];

class _Sky {
  const _Sky(this.top, this.mid, this.hor, this.night);
  final Color top;
  final Color mid;
  final Color hor;
  final double night;
}

class _Skyline {
  const _Skyline({
    required this.minW,
    required this.maxW,
    required this.minH,
    required this.maxH,
    required this.haze,
    required this.parallax,
    required this.windows,
    required this.gapMin,
    required this.gapMax,
  });
  final double minW, maxW, minH, maxH, haze, parallax, gapMin, gapMax;
  final bool windows;
}

const List<_Skyline> _skylines = <_Skyline>[
  _Skyline(minW: 30, maxW: 60, minH: 0.10, maxH: 0.30, haze: 0.70, parallax: 5, windows: false, gapMin: 2, gapMax: 14),
  _Skyline(minW: 38, maxW: 80, minH: 0.16, maxH: 0.44, haze: 0.42, parallax: 9, windows: true, gapMin: 0, gapMax: 10),
  _Skyline(minW: 50, maxW: 104, minH: 0.20, maxH: 0.58, haze: 0.14, parallax: 15, windows: true, gapMin: 0, gapMax: 8),
];

class StreetScenePainter extends CustomPainter {
  StreetScenePainter({
    required this.time,
    required this.brand,
    this.hour,
  }) : super(repaint: time) {
    _label = TextPainter(
      text: const TextSpan(
        text: 'GARBIGO',
        style: TextStyle(color: Color(0xF5FFFFFF), fontSize: 25, fontWeight: FontWeight.w800, letterSpacing: 0.4),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  final ValueListenable<double> time;
  final Color brand;
  final double? hour;

  late final TextPainter _label;
  final Paint _p = Paint();

  // Values of the current frame, set at the start of paint().
  late Canvas c;
  late double w, h, t, u, gy, sw, roadTop, roadH, night, day;
  late _Sky _sky;

  // Small helpers.

  static Color _hex(int v) => Color(0xFF000000 | v);

  static Color _mix(Color a, Color b, double k) => Color.lerp(a, b, k.clamp(0.0, 1.0).toDouble())!;

  static Color _a(Color col, double alpha) => col.withValues(alpha: alpha.clamp(0.0, 1.0).toDouble());

  static double _hash(num n) {
    final s = math.sin(n * 127.1 + 311.7) * 43758.5453;
    return s - s.floorToDouble();
  }

  static _Sky _skyAt(double hr) {
    for (var i = 0; i < _skyStops.length - 1; i++) {
      final a = _skyStops[i];
      final b = _skyStops[i + 1];
      if (hr >= a.h && hr <= b.h) {
        final t = (hr - a.h) / (b.h - a.h);
        final k = t * t * (3 - 2 * t);
        return _Sky(
          _mix(_hex(a.top), _hex(b.top), k),
          _mix(_hex(a.mid), _hex(b.mid), k),
          _mix(_hex(a.hor), _hex(b.hor), k),
          a.night + (b.night - a.night) * k,
        );
      }
    }
    final l = _skyStops.last;
    return _Sky(_hex(l.top), _hex(l.mid), _hex(l.hor), l.night);
  }

  Paint _solid(Color col) {
    return _p
      ..shader = null
      ..maskFilter = null
      ..style = PaintingStyle.fill
      ..strokeWidth = 0
      ..color = col;
  }

  Paint _shade(ui.Shader shader) {
    return _p
      ..maskFilter = null
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFFFFFFF)
      ..shader = shader;
  }

  Paint _line(Color col, double width, {StrokeCap cap = StrokeCap.butt}) {
    return _p
      ..shader = null
      ..maskFilter = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = cap
      ..color = col;
  }

  ui.Shader _vertical(double y0, double y1, List<Color> colors, [List<double>? stops]) {
    return ui.Gradient.linear(Offset(0, y0), Offset(0, y1), colors, stops);
  }

  ui.Shader _horizontal(double x0, double x1, List<Color> colors, [List<double>? stops]) {
    return ui.Gradient.linear(Offset(x0, 0), Offset(x1, 0), colors, stops);
  }

  /// A round soft glow.
  void _glow(Offset at, double radius, Color col, {double mid = 0.3, double midAlpha = 0.3}) {
    c.drawCircle(
      at,
      radius,
      _shade(ui.Gradient.radial(
        at,
        radius,
        [col, _a(col, col.a * midAlpha), _a(col, 0)],
        [0, mid, 1],
      )),
    );
  }

  /// A soft flattened blob, used for clouds and pools of lamp light.
  void _softEllipse(Offset at, double rx, double ry, Color col) {
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(1, ry / rx);
    c.drawCircle(
      Offset.zero,
      rx,
      _shade(ui.Gradient.radial(
        Offset.zero,
        rx,
        [col, _a(col, col.a * 0.55), _a(col, 0)],
        [0, 0.5, 1],
      )),
    );
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    c = canvas;
    w = size.width;
    h = size.height;
    t = time.value;
    final now = DateTime.now();
    final hr = hour ?? (now.hour + now.minute / 60.0 + now.second / 3600.0);
    _sky = _skyAt(hr);
    night = _sky.night;
    day = 1 - night;
    u = h / 760;
    gy = h * 0.70;
    sw = h * 0.05;
    roadTop = gy + sw;
    roadH = h - roadTop;

    c.save();
    c.clipRect(Offset.zero & size);
    _paintSky();
    _paintStars();
    _paintSun(hr);
    _paintMoon(hr);
    _paintClouds();
    _paintSkylines();
    _paintTrees();
    _paintGround();
    _paintLamps();
    _paintBins();
    _paintTruck();
    _paintBirds();
    _paintParticles();
    _paintFinish();
    c.restore();
  }

  void _paintSky() {
    c.drawRect(
      Rect.fromLTWH(0, 0, w, gy + 2),
      _shade(_vertical(0, gy, [_sky.top, _sky.mid, _sky.hor], const [0, 0.55, 1])),
    );
  }

  void _paintStars() {
    if (night <= 0.25) return;
    for (var i = 0; i < 120; i++) {
      final x = _hash(i * 3 + 1) * w;
      final y = _hash(i * 3 + 2) * gy * 0.75;
      final tw = 0.55 + 0.45 * math.sin(t * (0.8 + _hash(i) * 1.6) + i * 7);
      final alpha = (night - 0.2) * tw * (0.3 + 0.7 * _hash(i * 5 + 4));
      c.drawCircle(Offset(x, y), 0.6 + _hash(i * 7 + 3) * 1.1, _solid(Color.fromRGBO(255, 255, 255, alpha.clamp(0.0, 1.0).toDouble())));
    }
  }

  void _paintSun(double hr) {
    if (hr <= 5.0 || hr >= 19.6) return;
    final k = ((hr - 5.6) / 13.2).clamp(0.0, 1.0).toDouble();
    final x = w * (0.1 + 0.8 * k);
    final arc = math.sin(math.pi * k);
    final y = gy - arc * gy * 0.74;
    final low = 1 - arc;
    final tone = _mix(_hex(0xFFF4CC), _hex(0xFF8A40), math.pow(low, 1.4).toDouble());
    c.drawCircle(
      Offset(x, y),
      gy * 0.7,
      _shade(ui.Gradient.radial(
        Offset(x, y),
        gy * 0.7,
        [_a(tone, 0.65), _a(tone, 0.22), _a(tone, 0)],
        const [0, 0.25, 1],
      )),
    );
    c.drawCircle(Offset(x, y), h * 0.032, _solid(_a(_mix(tone, const Color(0xFFFFFFFF), 0.55), 0.95)));
  }

  void _paintMoon(double hr) {
    if (night <= 0.3) return;
    final kk = hr >= 19.4 ? hr - 19.4 : hr + 4.6;
    final k = (kk / 11).clamp(0.0, 1.0).toDouble();
    final x = w * (0.12 + 0.76 * k);
    final y = gy - math.sin(math.pi * k) * gy * 0.7;
    final r = h * 0.027;
    _glow(Offset(x, y), gy * 0.4, Color.fromRGBO(190, 214, 255, 0.38 * night), mid: 0.2, midAlpha: 0.4);
    c.drawCircle(Offset(x, y), r, _solid(Color.fromRGBO(246, 242, 228, (night * 1.4).clamp(0.0, 1.0).toDouble())));
    const craters = <List<double>>[
      [-0.3, -0.2, 0.28],
      [0.25, 0.1, 0.2],
      [-0.1, 0.35, 0.16],
    ];
    for (final cr in craters) {
      c.drawCircle(Offset(x + cr[0] * r, y + cr[1] * r), cr[2] * r, _solid(Color.fromRGBO(150, 150, 140, 0.18 * night)));
    }
  }

  void _paintClouds() {
    final base = _mix(const Color(0xFF707EAA), const Color(0xFFFFFFFF), day);
    final tone = _mix(base, _sky.hor, 0.4 + 0.3 * (1 - (day - 0.5).abs() * 2));
    for (var i = 0; i < 8; i++) {
      final cw = (190 + _hash(i + 11) * 240) * (gy / 560);
      final speed = 4 + _hash(i + 21) * 9;
      final span = w + cw * 2;
      final x = ((_hash(i + 31) * span + t * speed) % span) - cw;
      final y = gy * (0.08 + _hash(i + 41) * 0.40);
      final alpha = (0.34 + 0.34 * _hash(i + 51)) * (0.3 + 0.7 * day);
      final col = _a(tone, alpha);
      for (var k = 0; k < 6; k++) {
        final ox = (k - 2.5) * cw * 0.17 + (_hash(i * 9 + k) - 0.5) * cw * 0.08;
        final oy = -math.sin(k / 5 * math.pi) * cw * 0.06 + (_hash(i * 13 + k) - 0.5) * cw * 0.03;
        _softEllipse(
          Offset(x + cw / 2 + ox, y + oy),
          cw * (0.17 + _hash(i * 5 + k) * 0.1) * 1.5,
          cw * 0.075 * 1.5,
          col,
        );
      }
    }
  }

  void _paintSkylines() {
    final dayCol = _hex(0x42586A);
    final nightCol = _hex(0x0B121D);
    final litBase = 0.03 + night * 0.5;
    for (var li = 0; li < _skylines.length; li++) {
      final L = _skylines[li];
      final body = _mix(_mix(dayCol, nightCol, night), _sky.hor, L.haze);
      final edge = _mix(body, _mix(_hex(0xFFD2A0), _sky.hor, 0.3), 0.28 * day * (1 - L.haze));
      final dark = _mix(_sky.hor, _sky.top, 0.4);
      var x = -60 + math.sin(t * 0.05 + li) * L.parallax;
      var i = 0;
      while (x < w + 60) {
        final seed = li * 1000 + i;
        final bw = (L.minW + _hash(seed + 3) * (L.maxW - L.minW)) * u;
        final bh = (L.minH + _hash(seed + 9) * (L.maxH - L.minH)) * gy;
        final top = gy - bh;
        c.drawRect(Rect.fromLTWH(x, top, bw, bh + 2), _solid(body));
        c.drawRect(Rect.fromLTWH(x + bw * 0.86, top, bw * 0.14, bh + 2), _solid(edge));
        if (_hash(seed + 5) > 0.62) {
          final sw2 = bw * (0.4 + 0.2 * _hash(seed + 6));
          c.drawRect(Rect.fromLTWH(x + (bw - sw2) / 2, top - bh * 0.08, sw2, bh * 0.08 + 1), _solid(body));
        }
        if (L.windows) {
          final cw = (li == 2 ? 10 : 7) * u;
          final ch = (li == 2 ? 13 : 9) * u;
          final cols = ((bw - 6 * u) / cw).floor();
          final rows = ((bh - 12 * u) / ch).floor();
          for (var r = 0; r < rows; r++) {
            for (var cc = 0; cc < cols; cc++) {
              final id = seed * 97 + r * 13 + cc;
              final h0 = _hash(id);
              var lit = h0 < litBase;
              if (h0 > 0.94) lit = math.sin(t * 0.35 + h0 * 40) > 0.2;
              final rect = Rect.fromLTWH(x + 4 * u + cc * cw + 1, top + 8 * u + r * ch + 1, cw - 3 * u, ch - 4 * u);
              if (lit) {
                c.drawRect(
                  rect,
                  _solid(Color.fromRGBO(255, 200 + (_hash(id + 1) * 30).floor(), 120 + (_hash(id + 2) * 40).floor(), 0.55 + 0.4 * _hash(id + 3))),
                );
              } else {
                c.drawRect(rect, _solid(_a(dark, 0.10 + 0.06 * day * _hash(id + 4))));
              }
            }
          }
        }
        if (li == 2 && bh > gy * 0.4) {
          final ax = x + bw * 0.5;
          final tip = top - 0.07 * gy;
          c.drawLine(Offset(ax, top), Offset(ax, tip), _line(_mix(body, const Color(0xFF000000), 0.3), 1.4 * u));
          final on = ((t * 0.8 + _hash(seed) * 3) % 2) < 0.28;
          if (on) _glow(Offset(ax, tip), 10 * u, const Color(0xE6FF3C32), mid: 0.4, midAlpha: 0.3);
        }
        x += bw + (L.gapMin + _hash(seed + 17) * (L.gapMax - L.gapMin)) * u;
        i++;
      }
      // Air between the layers, thicker towards the ground.
      c.drawRect(
        Rect.fromLTWH(0, gy - gy * 0.45, w, gy * 0.45 + 2),
        _shade(_vertical(gy - gy * 0.45, gy, [_a(_sky.hor, 0), _a(_sky.hor, 0.55 * L.haze + 0.1)])),
      );
    }
  }

  void _paintTrees() {
    final n = (w / (88 * u)).ceil();
    final leaf = _mix(_hex(0x33753F), _hex(0x0D1E17), night);
    final leaf2 = _a(_mix(_hex(0x4C9A52), _hex(0x16352A), night), 0.7 * day + 0.15);
    final trunk = _mix(_hex(0x4A3526), const Color(0xFF000000), night * 0.6);
    const crown = <List<double>>[
      [-14, -44, 17],
      [12, -46, 18],
      [0, -60, 20],
      [-4, -38, 16],
      [16, -34, 13],
    ];
    const lights = <List<double>>[
      [-6, -62, 11],
      [8, -52, 9],
    ];
    for (var i = 0; i < n; i++) {
      final x = (i + 0.2 + _hash(i + 70) * 0.6) * 88 * u;
      final sc = (0.8 + 0.5 * _hash(i + 71)) * u;
      final sway = math.sin(t * 0.9 + i * 1.7) * 2.4 * u;
      final base = gy + 3 * u;
      c.drawRect(Rect.fromLTWH(x - 2.5 * sc, base - 30 * sc, 5 * sc, 30 * sc), _solid(trunk));
      for (final k in crown) {
        c.drawCircle(Offset(x + k[0] * sc + sway * (0.5 + 0.5 * (-k[1] / 60)), base + k[1] * sc), k[2] * sc, _solid(leaf));
      }
      for (final k in lights) {
        c.drawCircle(Offset(x + k[0] * sc + sway, base + k[1] * sc), k[2] * sc, _solid(leaf2));
      }
    }
  }

  void _paintGround() {
    // Pavement.
    c.drawRect(
      Rect.fromLTWH(0, gy, w, sw + 1),
      _shade(_vertical(gy, gy + sw, [
        _mix(_hex(0xBFBDB5), _hex(0x2A2C31), night),
        _mix(_hex(0x8F8E88), _hex(0x1A1C20), night),
      ])),
    );
    c.drawRect(Rect.fromLTWH(0, gy + sw - 2 * u, w, 2 * u), _solid(_a(_mix(_hex(0xD8D6CE), _hex(0x3A3D44), night), 0.9)));
    final joint = _line(Color.fromRGBO(0, 0, 0, 0.10 + 0.05 * night), 1);
    for (var x = 0.0; x < w; x += 46 * u) {
      c.drawLine(Offset(x, gy), Offset(x - 8 * u, gy + sw), joint);
    }
    // Tarmac with a little grit.
    c.drawRect(
      Rect.fromLTWH(0, roadTop, w, roadH + 1),
      _shade(_vertical(roadTop, h, [
        _mix(_hex(0x565A60), _hex(0x1D2026), night),
        _mix(_hex(0x30333A), _hex(0x0B0D11), night),
      ])),
    );
    for (var i = 0; i < 320; i++) {
      final x = _hash(i * 2 + 500) * w;
      final y = roadTop + _hash(i * 2 + 501) * roadH;
      c.drawRect(
        Rect.fromLTWH(x, y, 1.6 * u, 1.2 * u),
        _solid(_hash(i + 7) > 0.5 ? const Color(0x0DFFFFFF) : const Color(0x1F000000)),
      );
    }
    // Markings.
    c.drawRect(Rect.fromLTWH(0, roadTop + roadH * 0.07, w, 2 * u), _solid(Color.fromRGBO(240, 240, 230, 0.55 - 0.2 * night)));
    final laneY = roadTop + roadH * 0.76;
    final dash = _solid(Color.fromRGBO(255, 214, 90, 0.7 - 0.25 * night));
    for (var x = -20 * u; x < w; x += 92 * u) {
      c.drawRect(Rect.fromLTWH(x, laneY, 52 * u, 3 * u), dash);
    }
    final cx = w * 0.80;
    final bar = Color.fromRGBO(240, 240, 232, 0.5 - 0.2 * night);
    for (var i = 0; i < 7; i++) {
      final x0 = cx + i * 22 * u;
      final path = Path()
        ..moveTo(x0, roadTop + roadH * 0.10)
        ..lineTo(x0 + 14 * u, roadTop + roadH * 0.10)
        ..lineTo(x0 + 26 * u, roadTop + roadH * 0.66)
        ..lineTo(x0 + 8 * u, roadTop + roadH * 0.66)
        ..close();
      c.drawPath(path, _solid(bar));
    }
  }

  void _paintLamps() {
    final on = ((night - 0.12) / 0.4).clamp(0.0, 1.0).toDouble();
    final n = math.max(2, (w / (380 * u)).floor());
    final col = _mix(_hex(0x3A4048), _hex(0x0A0D12), night * 0.7);
    for (var i = 0; i < n; i++) {
      final x = (i + 0.5) * w / n + math.sin(i * 3.1) * 20 * u;
      final base = gy + sw * 0.55;
      final top = base - h * 0.30;
      final pole = Path()
        ..moveTo(x, base)
        ..lineTo(x, top)
        ..quadraticBezierTo(x, top - 10 * u, x + 16 * u, top - 10 * u)
        ..lineTo(x + 30 * u, top - 9 * u);
      c.drawPath(pole, _line(col, 4 * u));
      c.drawOval(Rect.fromCenter(center: Offset(x + 34 * u, top - 8 * u), width: 18 * u, height: 8 * u), _solid(col));
      if (on <= 0) continue;
      final hx = x + 34 * u;
      final hy = top - 5 * u;
      final f = on * (0.95 + 0.05 * math.sin(t * 11 + i * 5));
      final floor = roadTop + roadH * 0.45;
      final cone = Path()
        ..moveTo(hx - 6 * u, hy)
        ..lineTo(hx + 6 * u, hy)
        ..lineTo(hx + 110 * u, floor)
        ..lineTo(hx - 110 * u, floor)
        ..close();
      c.drawPath(
        cone,
        _shade(_vertical(hy, floor, [Color.fromRGBO(255, 214, 140, 0.30 * f), const Color(0x00FFD68C)])),
      );
      _glow(Offset(hx, hy), 70 * u, Color.fromRGBO(255, 226, 170, 0.85 * f), mid: 0.3, midAlpha: 0.3);
      _softEllipse(Offset(hx, roadTop + roadH * 0.30), 150 * u, 26 * u, Color.fromRGBO(255, 205, 130, 0.26 * f));
    }
  }

  void _paintBins() {
    const bins = <List<num>>[
      [0.16, 0x2F9E5B, 0],
      [0.195, 0x2E6FD0, 1],
      [0.23, 0xE2B534, 2],
      [0.86, 0x2F9E5B, 3],
      [0.895, 0x2E6FD0, 4],
    ];
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    for (final b in bins) {
      final x = w * b[0].toDouble();
      final i = b[2].toInt();
      final by = gy + sw * 0.78;
      final bw = 36 * u;
      final bh = 52 * u;
      final body = _mix(_hex(b[1].toInt()), _hex(0x050810), night * 0.55);
      c.drawOval(Rect.fromCenter(center: Offset(x, by), width: bw * 1.24, height: 10 * u), _solid(const Color(0x47000000)));
      final tub = Path()
        ..moveTo(x - bw / 2, by - bh)
        ..lineTo(x + bw / 2, by - bh)
        ..lineTo(x + bw * 0.4, by - 3 * u)
        ..lineTo(x - bw * 0.4, by - 3 * u)
        ..close();
      c.drawPath(
        tub,
        _shade(_horizontal(x - bw / 2, x + bw / 2, [
          _mix(body, black, 0.28),
          _mix(body, white, 0.12),
          _mix(body, black, 0.38),
        ], const [0, 0.45, 1])),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x - bw * 0.56, by - bh - 7 * u, bw * 1.12, 9 * u), Radius.circular(3 * u)),
        _solid(_mix(body, black, 0.42)),
      );
      c.drawRect(Rect.fromLTWH(x - bw * 0.5 + 3 * u, by - bh + 2 * u, 3 * u, bh * 0.7), _solid(const Color(0x2EFFFFFF)));
      // Recycling label.
      c.drawRect(Rect.fromLTWH(x - 7 * u, by - bh * 0.62, 14 * u, 16 * u), _solid(const Color(0xD9FFFFFF)));
      c.drawCircle(Offset(x, by - bh * 0.62 + 8 * u), 4 * u, _line(_mix(body, black, 0.2), 1.6 * u));
      // Fill level light, slowly creeping from green to red.
      final lvl = (t * 0.02 + i * 0.31) % 1;
      final led = lvl < 0.6 ? const Color(0xFF3CDC78) : (lvl < 0.85 ? const Color(0xFFFFBE3C) : const Color(0xFFFF5046));
      final pulse = 0.6 + 0.4 * math.sin(t * 3 + i);
      _glow(Offset(x, by - bh - 3 * u), 9 * u, _a(led, 0.9 * pulse), mid: 0.4, midAlpha: 0.3);
      c.drawCircle(Offset(x, by - bh - 3 * u), 2 * u, _solid(led));
    }
  }

  void _paintTruck() {
    final len = 380 * u;
    final speed = 64 * u;
    final span = w + len * 2 + 120 * u;
    final x0 = ((t * speed + w * 0.15) % span) - len - 60 * u;
    final ground = roadTop + roadH * 0.46;
    // A slow, tiny sway of the suspension. A fast bob looks like a rattling tractor, a driving truck glides.
    final bob = math.sin(t * 1.6) * 0.35 * u;
    final paint = _mix(brand, _hex(0x0B1410), night * 0.55);
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);

    c.save();
    c.translate(x0, ground + bob);
    c.scale(u, u);

    // Shadow on the road.
    c.drawOval(Rect.fromCenter(center: Offset(190, 2 - bob / u), width: 410, height: 20), _solid(const Color(0x57000000)));

    // Headlight beam at night.
    if (night > 0.2) {
      final f = math.min(1.0, (night - 0.2) * 1.6);
      final beam = Path()
        ..moveTo(372, -50)
        ..lineTo(720, -110)
        ..lineTo(720, 20)
        ..lineTo(372, -38)
        ..close();
      c.drawPath(
        beam,
        _shade(_horizontal(372, 700, [Color.fromRGBO(255, 244, 210, 0.55 * f), const Color(0x00FFF4D2)])),
      );
    }

    // Chassis.
    c.drawRect(const Rect.fromLTWH(6, -38, 362, 12), _solid(const Color(0xFF1B1F24)));

    // Body.
    final bodyPath = Path()
      ..moveTo(0, -36)
      ..lineTo(0, -98)
      ..quadraticBezierTo(0, -130, 32, -130)
      ..lineTo(252, -130)
      ..lineTo(252, -36)
      ..close();
    c.drawPath(
      bodyPath,
      _shade(_vertical(-130, -34, [_mix(paint, white, 0.16), paint, _mix(paint, black, 0.35)], const [0, 0.5, 1])),
    );
    c.drawRect(const Rect.fromLTWH(4, -90, 246, 9), _solid(const Color(0x24FFFFFF)));
    final rib = _solid(const Color(0x2E000000));
    for (var k = 0; k < 5; k++) {
      c.drawRect(Rect.fromLTWH(48.0 + k * 40, -128, 2, 90), rib);
    }

    // Hopper and the lifting arm at the back.
    final hopper = Path()
      ..moveTo(-16, -80)
      ..lineTo(6, -84)
      ..lineTo(6, -36)
      ..lineTo(-12, -36)
      ..close();
    c.drawPath(hopper, _solid(const Color(0xFF4B5259)));
    for (var k = 0; k < 4; k++) {
      c.drawRect(Rect.fromLTWH(-14.0 + k * 0.5, -76.0 + k * 10, 16, 3), _solid(const Color(0xFF2C3238)));
    }
    c.drawLine(const Offset(12, -104), const Offset(-8, -74), _line(const Color(0xFF8A9299), 4));

    // Lettering and the tick badge.
    _label.paint(c, Offset(44, -68 - _label.height / 2));
    const ink = Color(0xF5FFFFFF);
    c.drawCircle(const Offset(24, -68), 10, _line(ink, 3.2));
    final tick = Path()
      ..moveTo(19, -68)
      ..lineTo(24, -62)
      ..lineTo(30, -75);
    c.drawPath(tick, _line(ink, 3.2, cap: StrokeCap.round));

    // Cab.
    final cab = Path()
      ..moveTo(258, -36)
      ..lineTo(258, -120)
      ..lineTo(320, -122)
      ..quadraticBezierTo(342, -122, 352, -100)
      ..lineTo(372, -62)
      ..lineTo(372, -36)
      ..close();
    c.drawPath(
      cab,
      _shade(_vertical(-124, -34, [_mix(paint, white, 0.18), paint, _mix(paint, black, 0.38)], const [0, 0.6, 1])),
    );
    // Wheel arches, one over every axle, so the wheels sit in the body instead of in front of it.
    for (final cx in const [70.0, 124.0, 312.0]) {
      c.drawCircle(Offset(cx, -24), 28, _solid(const Color(0xFF0C0E11)));
    }
    final glass = Path()
      ..moveTo(268, -112)
      ..lineTo(318, -113)
      ..quadraticBezierTo(331, -113, 338, -98)
      ..lineTo(352, -72)
      ..lineTo(268, -72)
      ..close();
    c.drawPath(
      glass,
      _shade(_vertical(-114, -72, [
        const Color(0xF2BEE1FF),
        Color.fromRGBO(60 + (90 * day).floor(), 90 + (100 * day).floor(), 120 + (90 * day).floor(), 0.95),
      ])),
    );
    final glare = Path()
      ..moveTo(282, -112)
      ..lineTo(296, -112)
      ..lineTo(280, -72)
      ..lineTo(268, -72)
      ..lineTo(268, -100)
      ..close();
    c.drawPath(glare, _solid(const Color(0x47FFFFFF)));
    c.drawLine(const Offset(300, -68), const Offset(300, -38), _line(const Color(0x40000000), 1.5));
    c.drawRect(const Rect.fromLTWH(306, -60, 10, 3), _solid(const Color(0xFFD9DDE0)));
    c.drawRect(const Rect.fromLTWH(366, -46, 12, 10), _solid(const Color(0xFF262B30)));
    c.drawRect(const Rect.fromLTWH(250, -38, 128, 5), _solid(const Color(0xFF262B30)));
    c.drawRect(const Rect.fromLTWH(364, -62, 8, 10), _solid(const Color(0xFFFFF6D2)));
    if (night > 0.2) _glow(const Offset(370, -57), 26, const Color(0xE6FFF6D2), mid: 0.4, midAlpha: 0.3);
    c.drawRect(const Rect.fromLTWH(-3, -60, 5, 12), _solid(const Color(0xFFFF3B30)));
    if (night > 0.2) _glow(const Offset(-2, -54), 18, const Color(0xB3FF3228), mid: 0.4, midAlpha: 0.3);

    // Mirror and the amber beacon on the roof.
    c.drawRect(const Rect.fromLTWH(340, -90, 4, 22), _solid(const Color(0xFF1C2024)));
    c.drawRect(const Rect.fromLTWH(336, -96, 8, 14), _solid(const Color(0xFF1C2024)));
    final beacon = math.sin(t * 8) > 0;
    c.drawRect(const Rect.fromLTWH(296, -130, 14, 8), _solid(beacon ? const Color(0xFFFFB020) : const Color(0xFF7A5410)));
    if (beacon) _glow(const Offset(303, -130), 36, const Color(0xCCFFB020), mid: 0.4, midAlpha: 0.3);

    // Exhaust smoke.
    c.drawRect(const Rect.fromLTWH(252, -152, 5, 26), _solid(const Color(0xFF2A2F35)));
    for (var k = 0; k < 6; k++) {
      final q = (t * 0.9 + k / 6) % 1;
      c.drawCircle(Offset(254 - q * 52, -154 - q * 58), 4 + q * 16, _solid(Color.fromRGBO(190, 196, 204, (1 - q) * 0.34)));
    }

    // Front wheels, turning with the ground speed.
    final rot = x0 / (24 * u);
    for (final cx in const [70.0, 124.0, 312.0]) {
      c.drawCircle(Offset(cx, -24), 24, _solid(const Color(0xFF14171B)));
      c.drawCircle(Offset(cx, -24), 20, _solid(const Color(0xFF2B3036)));
      c.drawCircle(
        Offset(cx, -24),
        13.5,
        _shade(ui.Gradient.linear(Offset(cx - 14, -38), Offset(cx + 14, -10), const [Color(0xFFD8DDE2), Color(0xFF7E868E)])),
      );
      final bolt = _solid(const Color(0xFF4C545B));
      for (var j = 0; j < 6; j++) {
        final a = rot + j * math.pi / 3;
        c.drawCircle(Offset(cx + math.cos(a) * 8, -24 + math.sin(a) * 8), 2.1, bolt);
      }
      c.drawCircle(Offset(cx, -24), 4.5, _solid(const Color(0xFF303840)));
    }
    c.restore();
  }

  void _paintBirds() {
    if (day <= 0.3) return;
    for (var i = 0; i < 6; i++) {
      final sp = 18 + _hash(i + 80) * 14;
      final x = ((_hash(i + 81) * (w + 120) + t * sp) % (w + 120)) - 60;
      final y = gy * (0.10 + 0.28 * _hash(i + 82)) + math.sin(t * 0.7 + i) * 9;
      final wing = math.sin(t * (7 + _hash(i + 83) * 3) + i) * 5 * u;
      final bird = Path()
        ..moveTo(x - 9 * u, y - wing)
        ..quadraticBezierTo(x - 4 * u, y - wing * 0.2 - 2 * u, x, y)
        ..quadraticBezierTo(x + 4 * u, y - wing * 0.2 - 2 * u, x + 9 * u, y - wing);
      c.drawPath(bird, _line(Color.fromRGBO(30, 36, 44, 0.6 * day), 1.5 * u, cap: StrokeCap.round));
    }
  }

  void _paintParticles() {
    // Fireflies at night, drifting dust in the light of day.
    for (var i = 0; i < 26; i++) {
      final x = _hash(i + 90) * w + math.sin(t * 0.3 + i) * 28;
      final y = gy * (0.55 + 0.45 * _hash(i + 91)) + math.sin(t * 0.5 + i * 2) * 14 + h * 0.12 * _hash(i + 92);
      if (night > 0.35) {
        final blink = 0.2 + 0.8 * (0.5 + 0.5 * math.sin(t * 1.7 + i * 3));
        _glow(Offset(x, y), 7 * u, Color.fromRGBO(220, 255, 140, (0.9 * blink * night).clamp(0.0, 1.0).toDouble()), mid: 0.4, midAlpha: 0.3);
      } else {
        c.drawCircle(Offset(x, y), 1.3 * u, _solid(Color.fromRGBO(255, 255, 240, 0.22 * day)));
      }
    }
  }

  void _paintFinish() {
    // Darkened corners, then a little film grain so flat areas do not look digital.
    c.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      _shade(ui.Gradient.radial(
        Offset(w / 2, h * 0.55),
        math.max(w, h) * 0.78,
        const [Color(0x00000000), Color(0x00000000), Color(0x6B000000)],
        const [0, 0.55, 1],
      )),
    );
    final frame = (t * 12).floor();
    for (var i = 0; i < 200; i++) {
      final x = _hash(i * 2 + frame * 977) * w;
      final y = _hash(i * 2 + 1 + frame * 977) * h;
      c.drawRect(
        Rect.fromLTWH(x, y, 1.4, 1.4),
        _solid(_hash(i + frame) > 0.5 ? const Color(0x0DFFFFFF) : const Color(0x12000000)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant StreetScenePainter old) => old.brand != brand || old.hour != hour;
}
