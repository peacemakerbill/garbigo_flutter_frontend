import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/clock.dart';

/// A living street, drawn in code so it needs no image files, and lit and filmed to look like a photograph rather than a
/// drawing. It follows the real time of day (a sunrise, blue midday, a red sunset, a night with stars, a moon and lit
/// windows). The buildings are real materials seen in perspective (glass towers, concrete, brick) that blur with distance
/// like a long lens, the trees are made of hundreds of leaves, the sun casts soft shadows and light shafts, the road
/// glistens under the lamps at night, and the whole frame is graded, softened at the corners and given film grain.
/// Everything moves: clouds drift, birds fly, leaves sway, windows flicker, smart bins blink their fill level, and a
/// Garbigo truck drives past with turning wheels, a flashing beacon and exhaust. It is the backdrop of the sign in and
/// sign up screens.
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
  _SkyStop(6.8, 0x4A7DB8, 0xE9AE86, 0xFFD9A0, 0.1),
  _SkyStop(9, 0x3A82CC, 0x86BCE6, 0xD6E8F4, 0.0),
  _SkyStop(15, 0x3A82CC, 0x86BCE6, 0xD6E8F4, 0.0),
  _SkyStop(17.4, 0x4A78B4, 0xF0AE72, 0xFFD596, 0.05),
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

/// One row of buildings. The far rows are hazier and softer, the near row is sharp and has the most detail.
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
    required this.blur,
  });
  final double minW, maxW, minH, maxH, haze, parallax, gapMin, gapMax, blur;
  final bool windows;
}

const List<_Skyline> _skylines = <_Skyline>[
  _Skyline(minW: 34, maxW: 70, minH: 0.10, maxH: 0.32, haze: 0.74, parallax: 5, windows: false, gapMin: 0, gapMax: 10, blur: 2.4),
  _Skyline(minW: 44, maxW: 92, minH: 0.16, maxH: 0.46, haze: 0.44, parallax: 9, windows: true, gapMin: 0, gapMax: 8, blur: 1.1),
  _Skyline(minW: 58, maxW: 118, minH: 0.20, maxH: 0.60, haze: 0.14, parallax: 15, windows: true, gapMin: 0, gapMax: 6, blur: 0.0),
];

/// Wall colours of concrete, stone and plaster, then of brick, then the tints of glass towers.
const List<int> _wallColors = <int>[0xB9B2A6, 0x9AA3AD, 0xC8B79C, 0x8E96A0, 0xB4B9BE, 0xA79C8E, 0x7F8C97];
const List<int> _brickColors = <int>[0xA9695A, 0x95584C, 0xB67A62, 0x8A5A4A];
const List<int> _glassColors = <int>[0x3F6A86, 0x4D7C93, 0x35505F, 0x5A7E96, 0x2F4B5E];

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
  late double sunK, sunAlt, sunX, sunY, shadowDx, warm, clockHour;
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
      ..imageFilter = null
      ..blendMode = ui.BlendMode.srcOver
      ..style = PaintingStyle.fill
      ..strokeWidth = 0
      ..color = col;
  }

  Paint _shade(ui.Shader shader) {
    return _p
      ..maskFilter = null
      ..imageFilter = null
      ..blendMode = ui.BlendMode.srcOver
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFFFFFFF)
      ..shader = shader;
  }

  Paint _line(Color col, double width, {StrokeCap cap = StrokeCap.butt}) {
    return _p
      ..shader = null
      ..maskFilter = null
      ..imageFilter = null
      ..blendMode = ui.BlendMode.srcOver
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = cap
      ..color = col;
  }

  /// Blurs whatever is drawn with the paint (a soft shadow or glow).
  Paint _soft(Paint p, double sigma) {
    p.maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, sigma);
    return p;
  }

  /// Draws with the paint added to, or multiplied onto, what is already there.
  Paint _mode(Paint p, ui.BlendMode m) {
    p.blendMode = m;
    return p;
  }

  /// A paint for a layer, which blurs the layer as a camera lens blurs things that are out of focus.
  Paint _blurPaint(double sigma) {
    final p = Paint();
    p.imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
    return p;
  }

  /// Flutter accepts a gradient without stops only when it has exactly two colours.
  /// Any other count gets evenly spaced stops, so a three colour gradient cannot throw.
  List<double>? _spreadStops(List<Color> colors, List<double>? stops) {
    if (stops != null || colors.length == 2) {
      return stops;
    }
    final last = colors.length - 1;
    return [for (var i = 0; i < colors.length; i++) last > 0 ? i / last : 0.0];
  }

  ui.Shader _vertical(double y0, double y1, List<Color> colors, [List<double>? stops]) {
    return ui.Gradient.linear(Offset(0, y0), Offset(0, y1), colors, _spreadStops(colors, stops));
  }

  ui.Shader _horizontal(double x0, double x1, List<Color> colors, [List<double>? stops]) {
    return ui.Gradient.linear(Offset(x0, 0), Offset(x1, 0), colors, _spreadStops(colors, stops));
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

  /// A glow that adds light, so it brightens what is under it instead of covering it.
  void _bloom(Offset at, double radius, Color col) {
    c.drawCircle(
      at,
      radius,
      _mode(
        _shade(ui.Gradient.radial(at, radius, [col, _a(col, col.a * 0.32), _a(col, 0)], [0, 0.28, 1])),
        ui.BlendMode.plus,
      ),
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

  /// A shadow lying on the ground along the street, cast away from the sun.
  void _groundShadow(double x, double y, double length, double thick, double alpha) {
    if (alpha <= 0.01) return;
    final len = length * (0.35 + 1.3 * (1 - sunAlt));
    final cx = x + shadowDx * len * 0.5;
    c.drawOval(
      Rect.fromCenter(center: Offset(cx, y), width: len + thick, height: thick),
      _soft(_solid(Color.fromRGBO(8, 12, 18, alpha.clamp(0.0, 1.0).toDouble())), math.max(2.0, thick * 0.45)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    c = canvas;
    w = size.width;
    h = size.height;
    t = time.value;
    final now = DateTime.now();
    clockHour = hour ?? (now.hour + now.minute / 60.0 + now.second / 3600.0);
    _sky = _skyAt(clockHour);
    night = _sky.night;
    day = 1 - night;
    u = h / 760;
    gy = h * 0.70;
    sw = h * 0.05;
    roadTop = gy + sw;
    roadH = h - roadTop;
    sunK = ((clockHour - 5.6) / 13.2).clamp(0.0, 1.0).toDouble();
    sunAlt = math.sin(math.pi * sunK);
    sunX = w * (0.1 + 0.8 * sunK);
    sunY = gy - sunAlt * gy * 0.74;
    warm = math.pow(1 - sunAlt, 1.6).toDouble() * day;
    shadowDx = ((0.5 - sunK) * 2).clamp(-1.0, 1.0).toDouble();

    c.save();
    c.clipRect(Offset.zero & size);
    // The camera is never perfectly still. A very slow drift, with a little extra size so the edges never show.
    c.translate(w / 2, h / 2);
    c.scale(1.025);
    c.translate(-w / 2 + math.sin(t * 0.11) * 3.0 * u, -h / 2 + math.cos(t * 0.083) * 2.0 * u);
    _paintSky();
    _paintStars();
    _paintSun();
    _paintMoon();
    _paintClouds();
    _paintSkylines();
    _paintGround();
    _paintShadows();
    _paintTrees();
    _paintPeople();
    _paintLamps();
    _paintBins();
    _paintCars();
    _paintTruck();
    _paintBirds();
    _paintAtmosphere();
    c.restore();
    _paintFinish(size);
  }

  // ─── Sky ─────────────────────────────────────────────────────────────────

  void _paintSky() {
    c.drawRect(
      Rect.fromLTWH(-w * 0.1, -h * 0.1, w * 1.2, gy + h * 0.1 + 2),
      _shade(_vertical(-h * 0.1, gy, [_sky.top, _sky.mid, _sky.hor], const [0, 0.55, 1])),
    );
    // Sunlit haze low in the sky, brightest around the sun and at the horizon.
    final hazeCol = _mix(_sky.hor, _hex(0xFFF1DC), 0.35 * day);
    c.drawRect(
      Rect.fromLTWH(-w * 0.1, gy * 0.45, w * 1.2, gy * 0.58),
      _shade(_vertical(gy * 0.45, gy, [_a(hazeCol, 0), _a(hazeCol, 0.5 * day + 0.2)])),
    );
    if (day > 0.1) {
      _softEllipse(Offset(sunX, gy * 0.96), w * 0.55, gy * 0.22, _a(_mix(_hex(0xFFE9C4), _hex(0xFF9A56), warm), 0.34 * day));
    }
  }

  void _paintStars() {
    if (night <= 0.25) return;
    for (var i = 0; i < 170; i++) {
      final x = _hash(i * 3 + 1) * w;
      final y = _hash(i * 3 + 2) * gy * 0.78;
      final tw = 0.6 + 0.4 * math.sin(t * (0.8 + _hash(i) * 1.6) + i * 7);
      final bright = _hash(i * 5 + 4);
      final alpha = (night - 0.2) * tw * (0.25 + 0.75 * bright * bright);
      final tint = _mix(_hex(0xFFFFFF), _hash(i * 11) > 0.5 ? _hex(0xBFD4FF) : _hex(0xFFE3C2), 0.6);
      c.drawCircle(Offset(x, y), 0.5 + _hash(i * 7 + 3) * 0.9 * u, _solid(_a(tint, alpha)));
    }
  }

  void _paintSun() {
    if (clockHour <= 5.0 || clockHour >= 19.6) return;
    final tone = _mix(_hex(0xFFF4D6), _hex(0xFF9448), warm);
    // A wide halo, the sun itself so bright it has no edge, and a hot white core.
    _bloom(Offset(sunX, sunY), gy * 0.95, _a(tone, 0.5 * day));
    _bloom(Offset(sunX, sunY), gy * 0.30, _a(_mix(tone, const Color(0xFFFFFFFF), 0.5), 0.7 * day));
    c.drawCircle(
      Offset(sunX, sunY),
      h * 0.03,
      _shade(ui.Gradient.radial(
        Offset(sunX, sunY),
        h * 0.03,
        [_a(const Color(0xFFFFFFFF), 1.0), _a(_mix(tone, const Color(0xFFFFFFFF), 0.7), 0.95), _a(tone, 0)],
        const [0, 0.55, 1],
      )),
    );
  }

  void _paintMoon() {
    if (night <= 0.3) return;
    final kk = clockHour >= 19.4 ? clockHour - 19.4 : clockHour + 4.6;
    final k = (kk / 11).clamp(0.0, 1.0).toDouble();
    final x = w * (0.12 + 0.76 * k);
    final y = gy - math.sin(math.pi * k) * gy * 0.7;
    final r = h * 0.027;
    _bloom(Offset(x, y), gy * 0.42, Color.fromRGBO(170, 200, 255, 0.30 * night));
    // The disc is lit from one side, with the dark maria and crater rims that make it a moon and not a coin.
    c.drawCircle(
      Offset(x, y),
      r,
      _shade(ui.Gradient.radial(Offset(x - r * 0.3, y - r * 0.3), r * 1.5, [
        Color.fromRGBO(252, 248, 236, (night * 1.4).clamp(0.0, 1.0).toDouble()),
        Color.fromRGBO(214, 212, 204, (night * 1.4).clamp(0.0, 1.0).toDouble()),
        Color.fromRGBO(150, 152, 156, (night * 1.4).clamp(0.0, 1.0).toDouble()),
      ], const [0, 0.6, 1])),
    );
    const maria = <List<double>>[
      [-0.30, -0.18, 0.34],
      [0.28, 0.12, 0.26],
      [-0.08, 0.38, 0.20],
      [0.12, -0.42, 0.16],
    ];
    for (final m in maria) {
      c.drawCircle(Offset(x + m[0] * r, y + m[1] * r), m[2] * r, _solid(Color.fromRGBO(120, 124, 132, 0.30 * night)));
    }
    for (var i = 0; i < 9; i++) {
      final a = _hash(i + 300) * math.pi * 2;
      final d = math.sqrt(_hash(i + 310)) * 0.8;
      c.drawCircle(Offset(x + math.cos(a) * d * r, y + math.sin(a) * d * r), r * (0.05 + 0.07 * _hash(i + 320)), _solid(Color.fromRGBO(110, 112, 120, 0.22 * night)));
    }
  }

  /// Cumulus built from a hundred soft puffs. Each puff is bright on the side facing the sun and shaded underneath,
  /// which is what gives a cloud its volume.
  void _paintClouds() {
    final litCol = _mix(_mix(_hex(0xFFFFFF), _hex(0xFFE0BC), warm), _hex(0x5C6C90), night * 0.8);
    final midCol = _mix(_mix(_hex(0xEAF0F7), _hex(0xF6C9A8), warm), _hex(0x34415F), night * 0.85);
    final shadeCol = _mix(_mix(_hex(0xA9BBD2), _hex(0xCFA09A), warm), _hex(0x1C2640), night * 0.85);
    final dim = 0.2 + 0.8 * day;
    final dir = shadowDx > 0 ? -1.0 : 1.0;
    for (var i = 0; i < 7; i++) {
      final cw = (260 + _hash(i + 11) * 320) * u;
      final speed = 3 + _hash(i + 21) * 6;
      final span = w + cw * 2;
      final x = ((_hash(i + 31) * span + t * speed) % span) - cw;
      final y = gy * (0.14 + _hash(i + 41) * 0.40);
      final alpha = (0.5 + 0.4 * _hash(i + 51)) * dim;
      final depth = cw * 0.17;
      for (var k = 0; k < 36; k++) {
        final f = _hash(i * 97 + k * 3 + 1);
        final dome = math.pow(math.sin(math.pi * f), 0.8).toDouble();
        final lift = _hash(i * 97 + k * 3 + 2) * dome;
        final px = x + f * cw;
        final py = y - lift * depth;
        final r = cw * (0.045 + 0.075 * dome * (0.5 + 0.5 * _hash(i * 97 + k * 3 + 3)));
        final v = (1 - lift).clamp(0.0, 1.0).toDouble();
        final pc = _mix(litCol, shadeCol, math.pow(v, 1.6).toDouble() * 0.9);
        final focal = Offset(px + dir * r * 0.32, py - r * 0.4);
        c.drawCircle(
          Offset(px, py),
          r * 1.15,
          _shade(ui.Gradient.radial(
            Offset(px, py),
            r * 1.15,
            [_a(pc, alpha), _a(_mix(pc, midCol, 0.5), alpha * 0.7), _a(midCol, 0)],
            const [0, 0.62, 1],
            ui.TileMode.clamp,
            null,
            focal,
            0.0,
          )),
        );
      }
    }
    // A few long high streaks of thin cloud.
    for (var i = 0; i < 3; i++) {
      final x = ((_hash(i + 61) * (w + 400) + t * 2.2) % (w + 400)) - 200;
      final y = gy * (0.05 + 0.14 * _hash(i + 62));
      _softEllipse(Offset(x, y), (220 + 140 * _hash(i + 63)) * u, 9 * u, _a(litCol, 0.20 * dim));
    }
  }

  // ─── Buildings ───────────────────────────────────────────────────────────

  void _paintSkylines() {
    for (var li = 0; li < _skylines.length; li++) {
      final L = _skylines[li];
      // A long lens keeps one distance sharp. The rows behind it are out of focus, and the further, the softer.
      final blur = L.blur * math.max(0.7, u);
      if (blur > 0.25) c.saveLayer(Rect.fromLTWH(-w * 0.1, -h * 0.1, w * 1.2, gy + h * 0.1 + 8), _blurPaint(blur));
      _paintSkylineRow(li, L);
      if (blur > 0.25) c.restore();
      // Air between the rows, thicker towards the ground.
      c.drawRect(
        Rect.fromLTWH(-w * 0.1, gy - gy * 0.5, w * 1.2, gy * 0.5 + 2),
        _shade(_vertical(gy - gy * 0.5, gy, [_a(_sky.hor, 0), _a(_sky.hor, 0.5 * L.haze + 0.08)])),
      );
    }
  }

  void _paintSkylineRow(int li, _Skyline L) {
    var x = -80 + math.sin(t * 0.05 + li) * L.parallax;
    var i = 0;
    while (x < w * 1.1 + 80) {
      final seed = li * 1000 + i;
      final bw = (L.minW + _hash(seed + 3) * (L.maxW - L.minW)) * u;
      final bh = (L.minH + _hash(seed + 9) * (L.maxH - L.minH)) * gy;
      _paintBuilding(x, bw, bh, seed, li, L);
      x += bw + (L.gapMin + _hash(seed + 17) * (L.gapMax - L.gapMin)) * u;
      i++;
    }
  }

  /// One building: a lit and a shaded wall, the side wall that perspective shows, windows or a glass curtain wall, a
  /// roof with its machinery, and at street level a row of shops.
  void _paintBuilding(double x, double bw, double bh, int seed, int li, _Skyline L) {
    final top = gy - bh;
    final kind = _hash(seed + 31);
    final isGlass = kind < 0.36;
    final isBrick = kind >= 0.78;
    final raw = isGlass
        ? _hex(_glassColors[(_hash(seed + 33) * _glassColors.length).floor()])
        : (isBrick
            ? _hex(_brickColors[(_hash(seed + 33) * _brickColors.length).floor()])
            : _hex(_wallColors[(_hash(seed + 33) * _wallColors.length).floor()]));
    final sunLit = _mix(_hex(0xFFFFFF), _hex(0xFFB674), warm);
    final base = _mix(_mix(raw, _hex(0x070B12), night * 0.9), _sky.hor, L.haze);
    final lit = _mix(base, sunLit, (0.2 + 0.1 * sunAlt) * day * (1 - L.haze));
    final shade = _mix(base, _hex(0x0A1020), 0.3 + 0.2 * night);
    final sunOnLeft = shadowDx > 0;
    final rect = Rect.fromLTWH(x, top, bw, bh + 2);

    // The front wall, lit from the side the sun is on.
    c.drawRect(rect, _shade(_horizontal(x, x + bw, sunOnLeft ? [lit, base, shade] : [shade, base, lit], const [0, 0.5, 1])));
    // Sky reflected in the upper part, a darker foot where the street and shops sit.
    c.drawRect(
      rect,
      _shade(_vertical(top, gy, [
        _a(_mix(_sky.mid, _hex(0xFFFFFF), 0.2), 0.16 * day * (1 - 0.6 * L.haze)),
        _a(_sky.hor, 0),
        _a(const Color(0xFF000000), 0.2 + 0.1 * night),
      ], const [0, 0.5, 1])),
    );
    // Weathering: rain streaks running down the wall from the roof edge.
    if (li == 2) {
      for (var k = 0; k < 3; k++) {
        final sx = x + bw * (0.1 + 0.8 * _hash(seed + 40 + k));
        c.drawRect(Rect.fromLTWH(sx, top, (2 + 3 * _hash(seed + 44 + k)) * u, bh * (0.3 + 0.6 * _hash(seed + 48 + k))), _shade(_vertical(top, gy, [const Color(0x1A000000), const Color(0x00000000)])));
      }
    }

    // Perspective: the further a building is from the middle of the street, the more of its side wall shows.
    final off = ((x + bw / 2) - w / 2) / w;
    final f = off.abs() * 2;
    final sideW = bw * 0.34 * f;
    if (sideW > 1.5) {
      final onRight = off < 0;
      final x0 = onRight ? x + bw : x;
      final x1 = onRight ? x + bw + sideW : x - sideW;
      final hy = gy * 0.9;
      final nearTop = top;
      final farTop = top + (hy - top) * 0.16 * f;
      final farBottom = gy;
      final side = Path()
        ..moveTo(x0, nearTop)
        ..lineTo(x1, farTop)
        ..lineTo(x1, farBottom)
        ..lineTo(x0, gy + 2)
        ..close();
      final sideBase = _mix(shade, _hex(0x000000), 0.12);
      c.drawPath(
        side,
        _shade(_horizontal(x0, x1, onRight ? [sideBase, _mix(sideBase, _sky.hor, 0.25)] : [_mix(sideBase, _sky.hor, 0.25), sideBase])),
      );
    }

    // Glass catches a long streak of sunlight and sky.
    if (isGlass) {
      final band = Path()
        ..moveTo(x + bw * 0.18, top)
        ..lineTo(x + bw * 0.52, top)
        ..lineTo(x + bw * 0.34, gy)
        ..lineTo(x + bw * 0.02, gy)
        ..close();
      c.drawPath(
        band,
        _mode(
          _shade(_horizontal(x, x + bw * 0.6, [_a(sunLit, 0), _a(sunLit, (0.10 + 0.14 * sunAlt) * day * (1 - L.haze)), _a(sunLit, 0)])),
          ui.BlendMode.plus,
        ),
      );
    }

    final litBase = 0.03 + night * 0.5;
    final glassDay = _mix(_hex(0x23333F), _sky.mid, 0.30 * day);
    final glassNight = _hex(0x0A0F16);
    final glassCol = _mix(glassDay, glassNight, night);

    if (isGlass) {
      // Curtain wall: floor lines and mullions over the glass, with lit floors at night.
      final fh = (li == 2 ? 11.0 : 8.0) * u;
      final mw = (li == 2 ? 13.0 : 10.0) * u;
      final rows = ((bh - 14 * u) / fh).floor();
      final cols = (bw / mw).floor();
      if (li > 0) {
        for (var r = 0; r < rows; r++) {
          final y = top + 10 * u + r * fh;
          c.drawLine(Offset(x, y), Offset(x + bw, y), _line(Color.fromRGBO(6, 12, 20, 0.30 + 0.1 * night), math.max(0.6, 0.9 * u)));
        }
        for (var q = 1; q < cols; q++) {
          final xx = x + q * (bw / cols);
          c.drawLine(Offset(xx, top + 10 * u), Offset(xx, gy), _line(Color.fromRGBO(6, 12, 20, 0.16 + 0.05 * night), math.max(0.5, 0.7 * u)));
        }
        for (var r = 0; r < rows; r++) {
          for (var q = 0; q < cols; q++) {
            final id = seed * 97 + r * 13 + q;
            final h0 = _hash(id);
            var on = h0 < litBase;
            if (h0 > 0.95) on = math.sin(t * 0.35 + h0 * 40) > 0.2;
            if (!on) continue;
            final cell = bw / cols;
            c.drawRect(
              Rect.fromLTWH(x + q * cell + 0.6, top + 10 * u + r * fh + 0.7, cell - 1.2, fh - 1.4),
              _solid(Color.fromRGBO(255, 205 + (_hash(id + 1) * 30).floor(), 130 + (_hash(id + 2) * 50).floor(), 0.5 + 0.4 * _hash(id + 3))),
            );
          }
        }
      }
    } else if (L.windows) {
      final cw = (li == 2 ? 12.0 : 8.5) * u;
      final ch = (li == 2 ? 16.0 : 11.0) * u * (isBrick ? 1.12 : 1.0);
      final cols = ((bw - 8 * u) / cw).floor();
      final rows = ((bh - 26 * u) / ch).floor();
      final ox = x + (bw - cols * cw) / 2;
      final frame = _a(_mix(base, const Color(0xFFFFFFFF), 0.28 * day), 0.9);
      for (var r = 0; r < rows; r++) {
        for (var q = 0; q < cols; q++) {
          final id = seed * 97 + r * 13 + q;
          final h0 = _hash(id);
          var on = h0 < litBase;
          if (h0 > 0.94) on = math.sin(t * 0.35 + h0 * 40) > 0.2;
          final wx = ox + q * cw + cw * 0.16;
          final wy = top + 14 * u + r * ch + ch * 0.16;
          final ww = cw * 0.68;
          final wh = ch * 0.64;
          if (li == 2) {
            // Frame and shadow of the recess above the glass.
            c.drawRect(Rect.fromLTWH(wx - 1.2 * u, wy - 1.2 * u, ww + 2.4 * u, wh + 2.4 * u), _solid(frame));
          }
          if (on) {
            final warmWin = Color.fromRGBO(255, 196 + (_hash(id + 1) * 36).floor(), 112 + (_hash(id + 2) * 52).floor(), 0.6 + 0.35 * _hash(id + 3));
            c.drawRect(Rect.fromLTWH(wx, wy, ww, wh), _solid(warmWin));
            if (li == 2 && _hash(id + 8) > 0.55) {
              c.drawRect(Rect.fromLTWH(wx, wy, ww, wh * (0.2 + 0.4 * _hash(id + 9))), _solid(Color.fromRGBO(120, 70, 40, 0.45)));
            }
          } else {
            var pane = _mix(glassCol, _mix(glassCol, _hex(0xFFFFFF), 0.5), _hash(id + 4) * 0.35 * day);
            // Curtains and blinds drawn across some of the glass by day.
            if (day > 0.4 && _hash(id + 6) > 0.8) pane = _mix(pane, _hex(0xE8E2D4), 0.55);
            c.drawRect(Rect.fromLTWH(wx, wy, ww, wh), _solid(pane));
            // The sky shows in the top of the pane.
            c.drawRect(Rect.fromLTWH(wx, wy, ww, wh * 0.42), _solid(_a(_sky.hor, 0.26 * day)));
          }
          if (li == 2) {
            c.drawRect(Rect.fromLTWH(wx - 1.5 * u, wy + wh, ww + 3 * u, 1.6 * u), _solid(_a(_mix(base, const Color(0xFFFFFFFF), 0.5 * day), 0.55)));
          }
        }
      }
      // Floor bands and a cornice.
      if (li == 2) {
        c.drawRect(Rect.fromLTWH(x - 1.5 * u, top - 3.5 * u, bw + 3 * u, 3.5 * u), _solid(_mix(lit, const Color(0xFFFFFFFF), 0.12 * day)));
        c.drawRect(Rect.fromLTWH(x - 1.5 * u, top, bw + 3 * u, 1.4 * u), _solid(_a(const Color(0xFF000000), 0.25)));
      }
    }

    // Roof: a parapet edge, plant, a water tank, and on the tallest an aerial with a red light.
    final roofCol = _mix(base, _hex(0x1A222B), 0.35);
    if (li > 0) {
      if (_hash(seed + 5) > 0.45) {
        final rw = bw * (0.18 + 0.2 * _hash(seed + 6));
        c.drawRect(Rect.fromLTWH(x + bw * (0.1 + 0.5 * _hash(seed + 7)), top - 7 * u, rw, 7 * u), _solid(roofCol));
      }
      if (_hash(seed + 12) > 0.7) {
        final tx = x + bw * (0.55 + 0.3 * _hash(seed + 13));
        c.drawRect(Rect.fromLTWH(tx, top - 12 * u, 8 * u, 10 * u), _solid(_mix(roofCol, const Color(0xFF6A4B3A), 0.4)));
        c.drawRect(Rect.fromLTWH(tx - 1 * u, top - 14 * u, 10 * u, 2.5 * u), _solid(_mix(roofCol, const Color(0xFF000000), 0.3)));
      }
    }
    if (li == 2 && bh > gy * 0.4) {
      final ax = x + bw * 0.5;
      final tip = top - 0.07 * gy;
      c.drawLine(Offset(ax, top), Offset(ax, tip), _line(_mix(base, const Color(0xFF000000), 0.3), 1.4 * u));
      final blink = ((t * 0.8 + _hash(seed) * 3) % 2) < 0.28;
      if (blink) _glow(Offset(ax, tip), 10 * u, const Color(0xE6FF3C32), mid: 0.4, midAlpha: 0.3);
    }

    // Street level: shop fronts with awnings, lit at dusk.
    if (li == 2) {
      final sh = 22 * u;
      c.drawRect(Rect.fromLTWH(x, gy - sh, bw, sh + 1), _solid(_mix(base, const Color(0xFF000000), 0.5)));
      final shops = (bw / (30 * u)).floor();
      if (shops > 0) {
        final cell = bw / shops;
        for (var s = 0; s < shops; s++) {
          final id = seed * 31 + s;
          final awn = _mix(const [Color(0xFFC0392B), Color(0xFF2E7D6B), Color(0xFFD9A441), Color(0xFF3B6EA8)][(_hash(id) * 4).floor()], _hex(0x0A0A12), night * 0.6);
          c.drawRect(Rect.fromLTWH(x + s * cell + 2 * u, gy - sh + 1.5 * u, cell - 4 * u, 5 * u), _solid(awn));
          final glassY = gy - sh + 7.5 * u;
          final on = _hash(id + 3) < 0.35 + night * 0.55;
          c.drawRect(
            Rect.fromLTWH(x + s * cell + 3 * u, glassY, cell - 6 * u, sh - 8.5 * u),
            _solid(on ? Color.fromRGBO(255, 190, 110, 0.30 + 0.35 * night) : _a(glassCol, 0.9)),
          );
        }
      }
    }
  }

  // ─── Ground ──────────────────────────────────────────────────────────────

  void _paintGround() {
    final padX = w * 0.1;
    // Pavement in worn slabs.
    c.drawRect(
      Rect.fromLTWH(-padX, gy, w + padX * 2, sw + 1),
      _shade(_vertical(gy, gy + sw, [
        _mix(_hex(0xB9B6AD), _hex(0x24272D), night),
        _mix(_hex(0x938F86), _hex(0x181A1F), night),
      ])),
    );
    final slab = 54 * u;
    for (var i = -2; i < (w / slab).ceil() + 3; i++) {
      final sx = i * slab + 0.0;
      final tone = _hash(i + 600);
      c.drawRect(
        Rect.fromLTWH(sx, gy, slab, sw * 0.5),
        _solid(Color.fromRGBO(tone > 0.5 ? 255 : 0, tone > 0.5 ? 255 : 0, tone > 0.5 ? 255 : 0, 0.02 + 0.05 * (tone - 0.5).abs())),
      );
      c.drawLine(Offset(sx, gy), Offset(sx - 9 * u, gy + sw), _line(Color.fromRGBO(0, 0, 0, 0.16 + 0.06 * night), 1.0));
    }
    c.drawLine(Offset(-padX, gy + sw * 0.5), Offset(w + padX, gy + sw * 0.5), _line(Color.fromRGBO(0, 0, 0, 0.10), 1.0));
    // The kerb: a lit top edge and a darker face, the one detail that makes the pavement stand above the road.
    final kerbTop = gy + sw - 3.2 * u;
    c.drawRect(Rect.fromLTWH(-padX, kerbTop, w + padX * 2, 2.2 * u), _solid(_mix(_hex(0xD6D3CA), _hex(0x3B3E46), night)));
    c.drawRect(
      Rect.fromLTWH(-padX, kerbTop + 2.2 * u, w + padX * 2, 4.2 * u),
      _shade(_vertical(kerbTop + 2.2 * u, kerbTop + 6.4 * u, [
        _mix(_hex(0x8A877F), _hex(0x1C1E23), night),
        _mix(_hex(0x55534F), _hex(0x0D0E11), night),
      ])),
    );
    // Tarmac.
    c.drawRect(
      Rect.fromLTWH(-padX, roadTop + 3 * u, w + padX * 2, roadH + 1),
      _shade(_vertical(roadTop, h, [
        _mix(_hex(0x585C62), _hex(0x1A1D23), night),
        _mix(_hex(0x3A3D43), _hex(0x0B0D11), night),
        _mix(_hex(0x2C2F35), _hex(0x08090C), night),
      ], const [0, 0.5, 1])),
    );
    // Where tyres have polished the surface, two darker bands along the lane.
    final laneY = roadTop + roadH * 0.76;
    c.drawRect(Rect.fromLTWH(-padX, roadTop + roadH * 0.28, w + padX * 2, roadH * 0.12), _soft(_solid(Color.fromRGBO(0, 0, 0, 0.16)), 10 * u));
    c.drawRect(Rect.fromLTWH(-padX, roadTop + roadH * 0.50, w + padX * 2, roadH * 0.10), _soft(_solid(Color.fromRGBO(0, 0, 0, 0.14)), 10 * u));
    // Sky mirrored faintly in the road surface, stronger when the road is wet at night.
    c.drawRect(
      Rect.fromLTWH(-padX, roadTop + 3 * u, w + padX * 2, roadH * 0.5),
      _shade(_vertical(roadTop, roadTop + roadH * 0.5, [_a(_sky.hor, 0.10 * day + 0.07 * night), _a(_sky.hor, 0)])),
    );
    // Grit, in two sizes.
    final bright = <Offset>[];
    final dark = <Offset>[];
    for (var i = 0; i < 900; i++) {
      final x = _hash(i * 2 + 500) * w;
      final y = roadTop + 4 * u + _hash(i * 2 + 501) * (roadH - 4 * u);
      if (_hash(i + 7) > 0.5) {
        bright.add(Offset(x, y));
      } else {
        dark.add(Offset(x, y));
      }
    }
    c.drawPoints(ui.PointMode.points, bright, _line(Color.fromRGBO(255, 255, 255, 0.07 * day + 0.04), 1.6 * u));
    c.drawPoints(ui.PointMode.points, dark, _line(const Color(0x2A000000), 1.7 * u));
    // Patched repairs and cracks.
    for (var i = 0; i < 4; i++) {
      final px = w * (0.12 + 0.24 * i + 0.06 * _hash(i + 640));
      final py = roadTop + roadH * (0.22 + 0.5 * _hash(i + 641));
      c.drawOval(Rect.fromLTWH(px, py, (70 + 80 * _hash(i + 642)) * u, (9 + 9 * _hash(i + 643)) * u), _soft(_solid(Color.fromRGBO(0, 0, 0, 0.16)), 4 * u));
      final crack = Path()
        ..moveTo(px - 30 * u, py + 14 * u)
        ..lineTo(px - 10 * u, py + 8 * u)
        ..lineTo(px + 14 * u, py + 16 * u)
        ..lineTo(px + 40 * u, py + 9 * u);
      c.drawPath(crack, _line(Color.fromRGBO(0, 0, 0, 0.30), 0.9 * u));
    }
    // Manhole cover.
    final mx = w * 0.46;
    final my = roadTop + roadH * 0.62;
    c.drawOval(Rect.fromCenter(center: Offset(mx, my), width: 46 * u, height: 12 * u), _solid(Color.fromRGBO(20, 22, 26, 0.55)));
    c.drawOval(Rect.fromCenter(center: Offset(mx, my - 0.8 * u), width: 38 * u, height: 8.6 * u), _solid(_mix(_hex(0x62656B), _hex(0x15171B), night)));
    for (var i = -3; i <= 3; i++) {
      c.drawLine(Offset(mx + i * 5 * u, my - 3.6 * u), Offset(mx + i * 5 * u, my + 1.8 * u), _line(Color.fromRGBO(0, 0, 0, 0.35), 0.8 * u));
    }
    // Markings, worn and chipped.
    c.drawRect(Rect.fromLTWH(-padX, roadTop + roadH * 0.07, w + padX * 2, 2.2 * u), _solid(Color.fromRGBO(238, 238, 228, 0.52 - 0.22 * night)));
    final dash = _solid(Color.fromRGBO(255, 214, 90, 0.68 - 0.28 * night));
    for (var x = -20 * u; x < w + 40; x += 92 * u) {
      c.drawRect(Rect.fromLTWH(x, laneY, 52 * u, 3 * u), dash);
      c.drawRect(Rect.fromLTWH(x + 6 * u, laneY, 10 * u, 3 * u), _solid(Color.fromRGBO(0, 0, 0, 0.18)));
    }
    final cx = w * 0.80;
    final bar = Color.fromRGBO(240, 240, 232, 0.42 - 0.18 * night);
    for (var i = 0; i < 7; i++) {
      final x0 = cx + i * 22 * u;
      final path = Path()
        ..moveTo(x0, roadTop + roadH * 0.10)
        ..lineTo(x0 + 14 * u, roadTop + roadH * 0.10)
        ..lineTo(x0 + 26 * u, roadTop + roadH * 0.66)
        ..lineTo(x0 + 8 * u, roadTop + roadH * 0.66)
        ..close();
      c.drawPath(path, _solid(bar));
      for (var k = 0; k < 5; k++) {
        c.drawCircle(Offset(x0 + 3 * u + _hash(i * 7 + k) * 14 * u, roadTop + roadH * (0.12 + 0.52 * _hash(i * 5 + k + 40))), (1.2 + 1.6 * _hash(i * 3 + k + 90)) * u, _solid(Color.fromRGBO(50, 52, 58, 0.45)));
      }
    }
  }

  /// Soft shadows on the pavement and road, cast away from the sun and short at noon. At night the lamps wet the road.
  void _paintShadows() {
    final k = day * (0.25 + 0.75 * sunAlt);
    // Trees.
    final n = (w / (96 * u)).ceil();
    for (var i = 0; i < n; i++) {
      final x = (i + 0.2 + _hash(i + 70) * 0.6) * 96 * u;
      final sc = (0.9 + 0.5 * _hash(i + 71)) * u * 1.15;
      _groundShadow(x, gy + sw * 0.62, 90 * sc, 12 * u, 0.30 * k);
    }
    // Bins.
    for (final b in _binList()) {
      _groundShadow(w * b[0].toDouble(), gy + sw * 0.9, 42 * u, 6 * u, 0.40 * k);
    }
    // The truck, a long low shadow under it.
    final truckX = _truckX();
    _groundShadow(truckX + 190 * u, roadTop + roadH * 0.46 + 4 * u, 330 * u, 20 * u, 0.30 * k);
    // Light on a wet road: each lamp leaves a long bright streak straight down.
    final on = ((night - 0.12) / 0.4).clamp(0.0, 1.0).toDouble();
    if (on > 0) {
      final n2 = math.max(2, (w / (380 * u)).floor());
      for (var i = 0; i < n2; i++) {
        final lx = (i + 0.5) * w / n2 + math.sin(i * 3.1) * 20 * u + 34 * u;
        c.drawRect(
          Rect.fromLTWH(lx - 7 * u, roadTop + 6 * u, 14 * u, roadH * 0.86),
          _mode(_soft(_shade(_vertical(roadTop, h, [Color.fromRGBO(255, 214, 140, 0.34 * on), const Color(0x00FFD68C)])), 5 * u), ui.BlendMode.plus),
        );
        c.drawOval(
          Rect.fromCenter(center: Offset(lx, roadTop + roadH * 0.16), width: 120 * u, height: 14 * u),
          _mode(_soft(_solid(Color.fromRGBO(255, 214, 140, 0.18 * on)), 6 * u), ui.BlendMode.plus),
        );
      }
    }
  }

  // ─── Trees ───────────────────────────────────────────────────────────────

  /// Street trees. Each is a tapering trunk with branches and a crown of a couple of hundred leaves, lit on the side
  /// facing the sun and dark inside.
  void _paintTrees() {
    final n = (w / (96 * u)).ceil();
    final deep = _mix(_hex(0x16381F), _hex(0x050C09), night * 0.85);
    final mid = _mix(_mix(_hex(0x2F6B35), _hex(0x4F7A2C), warm * 0.5), _hex(0x0A1810), night * 0.85);
    final light = _mix(_mix(_hex(0x6BA64A), _hex(0xB6C65A), warm * 0.6), _hex(0x14281A), night * 0.85);
    final hot = _mix(_mix(_hex(0xA6D36A), _hex(0xE8D27A), warm * 0.7), _hex(0x1C3322), night * 0.85);
    final bark = _mix(_hex(0x5A4332), _hex(0x08090A), night * 0.8);
    final barkLit = _mix(_hex(0x8A6B4E), _hex(0x0E0F10), night * 0.8);
    final toSun = shadowDx > 0 ? -1.0 : 1.0;
    for (var i = 0; i < n; i++) {
      final x = (i + 0.2 + _hash(i + 70) * 0.6) * 96 * u;
      final sc = (0.9 + 0.5 * _hash(i + 71)) * u * 1.15;
      final sway = math.sin(t * 0.9 + i * 1.7) * 2.2 * u;
      final base = gy + sw * 0.62;
      final trunkH = 50 * sc;
      // Trunk: wider at the foot, with a lit edge.
      final trunk = Path()
        ..moveTo(x - 4.5 * sc, base)
        ..lineTo(x + 4.5 * sc, base)
        ..lineTo(x + 2.6 * sc + sway * 0.1, base - trunkH)
        ..lineTo(x - 2.6 * sc + sway * 0.1, base - trunkH)
        ..close();
      c.drawPath(trunk, _shade(_horizontal(x - 4.5 * sc, x + 4.5 * sc, toSun < 0 ? [barkLit, bark, _mix(bark, const Color(0xFF000000), 0.5)] : [_mix(bark, const Color(0xFF000000), 0.5), bark, barkLit], const [0, 0.45, 1])));
      // Branches into the crown.
      for (var b = 0; b < 4; b++) {
        final dirx = (b - 1.5) * 15 * sc;
        c.drawLine(Offset(x + sway * 0.1, base - trunkH * 0.82), Offset(x + dirx + sway * 0.55, base - trunkH - 22 * sc - (b % 2) * 12 * sc), _line(bark, 2.4 * sc, cap: StrokeCap.round));
      }
      // The crown.
      final ccx = x + sway * 0.6;
      final ccy = base - trunkH - 28 * sc;
      final rx = 42 * sc;
      final ry = 36 * sc;
      // A dark core so no gaps show daylight through the whole tree.
      for (var k = 0; k < 7; k++) {
        final a = _hash(i * 31 + k) * math.pi * 2;
        c.drawCircle(Offset(ccx + math.cos(a) * rx * 0.45, ccy + math.sin(a) * ry * 0.45), 17 * sc, _solid(deep));
      }
      // The crown is several rounded lobes, so its outline is irregular like a real tree.
      const lobes = <List<double>>[
        [-0.50, 0.12],
        [0.50, 0.10],
        [0.0, -0.46],
        [-0.18, 0.34],
        [0.28, -0.20],
      ];
      for (var k = 0; k < 150; k++) {
        final lobeIndex = (_hash(i * 977 + k * 2 + 3) * 5).floor();
        final lb = lobes[lobeIndex];
        final jx = (_hash(i * 13 + lobeIndex) - 0.5) * 0.18;
        final a = _hash(i * 977 + k * 2) * math.pi * 2;
        final rr = math.sqrt(_hash(i * 977 + k * 2 + 1));
        final lx = (lb[0] + jx) * rx + math.cos(a) * rr * rx * 0.56;
        final ly = lb[1] * ry + math.sin(a) * rr * ry * 0.56;
        // How much this leaf faces the light: toward the sun side and the top of the crown.
        final facing = (0.5 + 0.5 * (lx / rx) * toSun * 0.9 - 0.5 * (ly / ry) * 0.9 + (_hash(i * 977 + k + 5000) - 0.5) * 0.7).clamp(0.0, 1.0).toDouble();
        final inner = (1 - rr).clamp(0.0, 1.0).toDouble();
        final col = facing > 0.78 ? _mix(light, hot, (facing - 0.78) * 4.5) : (facing > 0.42 ? _mix(mid, light, (facing - 0.42) / 0.36) : _mix(deep, mid, facing / 0.42));
        final dim = _mix(col, deep, inner * 0.55);
        final s = (3.0 + 3.2 * _hash(i * 977 + k + 9000)) * sc;
        c.drawOval(Rect.fromCenter(center: Offset(ccx + lx, ccy + ly), width: s * 1.5, height: s), _solid(dim));
      }
    }
  }

  // ─── Street furniture ────────────────────────────────────────────────────

  void _paintLamps() {
    final on = ((night - 0.12) / 0.4).clamp(0.0, 1.0).toDouble();
    final n = math.max(2, (w / (380 * u)).floor());
    final col = _mix(_hex(0x4A525B), _hex(0x0A0D12), night * 0.7);
    final colLit = _mix(_hex(0xAEB6BF), _hex(0x2A2F36), night * 0.6);
    for (var i = 0; i < n; i++) {
      final x = (i + 0.5) * w / n + math.sin(i * 3.1) * 20 * u;
      final base = gy + sw * 0.55;
      final top = base - h * 0.30;
      // A tapering steel pole, bright down the lit side, with a collar at the foot.
      final pole = Path()
        ..moveTo(x - 3.2 * u, base)
        ..lineTo(x + 3.2 * u, base)
        ..lineTo(x + 1.8 * u, top)
        ..lineTo(x - 1.8 * u, top)
        ..close();
      c.drawPath(pole, _shade(_horizontal(x - 3.2 * u, x + 3.2 * u, shadowDx > 0 ? [colLit, col, _mix(col, const Color(0xFF000000), 0.5)] : [_mix(col, const Color(0xFF000000), 0.5), col, colLit], const [0, 0.5, 1])));
      c.drawRect(Rect.fromLTWH(x - 5.5 * u, base - 14 * u, 11 * u, 14 * u), _solid(_mix(col, const Color(0xFF000000), 0.2)));
      c.drawRect(Rect.fromLTWH(x - 4.5 * u, base - 15.5 * u, 9 * u, 2 * u), _solid(colLit));
      final arm = Path()
        ..moveTo(x, top + 2 * u)
        ..quadraticBezierTo(x, top - 11 * u, x + 17 * u, top - 11 * u)
        ..lineTo(x + 30 * u, top - 10 * u);
      c.drawPath(arm, _line(col, 3.2 * u));
      // The lamp head.
      final hx = x + 34 * u;
      final hy = top - 8 * u;
      c.drawOval(Rect.fromCenter(center: Offset(hx, hy), width: 22 * u, height: 8 * u), _solid(col));
      c.drawOval(Rect.fromCenter(center: Offset(hx, hy - 1.2 * u), width: 20 * u, height: 3.6 * u), _solid(colLit));
      c.drawOval(Rect.fromCenter(center: Offset(hx, hy + 2.2 * u), width: 16 * u, height: 3.2 * u), _solid(_mix(_hex(0xC9CED2), _hex(0xFFEBC4), on)));
      if (on <= 0) continue;
      final f = on * (0.96 + 0.04 * math.sin(t * 11 + i * 5));
      final floor = roadTop + roadH * 0.45;
      final cone = Path()
        ..moveTo(hx - 7 * u, hy + 3 * u)
        ..lineTo(hx + 7 * u, hy + 3 * u)
        ..lineTo(hx + 118 * u, floor)
        ..lineTo(hx - 118 * u, floor)
        ..close();
      c.drawPath(
        cone,
        _mode(_shade(_vertical(hy, floor, [Color.fromRGBO(255, 214, 140, 0.30 * f), const Color(0x00FFD68C)])), ui.BlendMode.plus),
      );
      _bloom(Offset(hx, hy + 2 * u), 80 * u, Color.fromRGBO(255, 226, 170, 0.8 * f));
      _softEllipse(Offset(hx, roadTop + roadH * 0.30), 160 * u, 26 * u, Color.fromRGBO(255, 205, 130, 0.24 * f));
    }
  }

  List<List<num>> _binList() {
    return <List<num>>[
      [0.16, 0x2F9E5B, 0],
      [0.195, 0x2E6FD0, 1],
      [0.23, 0xE2B534, 2],
      [0.86, 0x2F9E5B, 3],
      [0.895, 0x2E6FD0, 4],
    ];
  }

  /// Wheelie bins, with a hinged lid, ribs, wheels, a printed recycling mark and the little light that shows how full
  /// they are.
  void _paintBins() {
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    for (final b in _binList()) {
      final x = w * b[0].toDouble();
      final i = b[2].toInt();
      final by = gy + sw * 0.78;
      final bw = 36 * u;
      final bh = 52 * u;
      final body = _mix(_hex(b[1].toInt()), _hex(0x050810), night * 0.6);
      final litSide = shadowDx > 0 ? 0 : 2;
      // Contact shadow right under it.
      c.drawOval(Rect.fromCenter(center: Offset(x, by + 0.5 * u), width: bw * 1.2, height: 7 * u), _soft(_solid(const Color(0x8C000000)), 2.2 * u));
      // Wheels behind the body.
      c.drawCircle(Offset(x - bw * 0.3, by - 2.6 * u), 3.4 * u, _solid(const Color(0xFF14161A)));
      c.drawCircle(Offset(x + bw * 0.3, by - 2.6 * u), 3.4 * u, _solid(const Color(0xFF14161A)));
      final tub = Path()
        ..moveTo(x - bw / 2, by - bh)
        ..lineTo(x + bw / 2, by - bh)
        ..lineTo(x + bw * 0.4, by - 4 * u)
        ..lineTo(x - bw * 0.4, by - 4 * u)
        ..close();
      final cols = <Color>[_mix(body, black, 0.32), _mix(body, white, 0.10), _mix(body, black, 0.42)];
      if (litSide == 0) {
        cols[0] = _mix(body, white, 0.16);
        cols[1] = body;
      } else {
        cols[2] = _mix(body, white, 0.14);
        cols[1] = body;
      }
      c.drawPath(tub, _shade(_horizontal(x - bw / 2, x + bw / 2, cols, const [0, 0.5, 1])));
      // Moulded ribs across the body.
      for (var k = 0; k < 3; k++) {
        final ry = by - bh * (0.22 + 0.2 * k);
        c.drawLine(Offset(x - bw * 0.46, ry), Offset(x + bw * 0.46, ry), _line(Color.fromRGBO(0, 0, 0, 0.22), 1.1 * u));
        c.drawLine(Offset(x - bw * 0.46, ry + 1.1 * u), Offset(x + bw * 0.46, ry + 1.1 * u), _line(Color.fromRGBO(255, 255, 255, 0.10 * day), 0.8 * u));
      }
      // Lid with a lip, a handle and a bright top edge.
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x - bw * 0.56, by - bh - 7 * u, bw * 1.12, 9 * u), Radius.circular(2.6 * u)),
        _shade(_vertical(by - bh - 7 * u, by - bh + 2 * u, [_mix(body, white, 0.18), _mix(body, black, 0.42)])),
      );
      c.drawRect(Rect.fromLTWH(x - bw * 0.56, by - bh - 7 * u, bw * 1.12, 1.4 * u), _solid(_a(white, 0.34 * day)));
      c.drawRect(Rect.fromLTWH(x - bw * 0.22, by - bh - 11 * u, bw * 0.44, 4 * u), _solid(_mix(body, black, 0.5)));
      // Printed label with the three-arrow recycling mark.
      c.drawRect(Rect.fromLTWH(x - 8 * u, by - bh * 0.7, 16 * u, 18 * u), _solid(_a(white, 0.82)));
      final arrows = Path()
        ..moveTo(x, by - bh * 0.7 + 3.5 * u)
        ..lineTo(x + 4.6 * u, by - bh * 0.7 + 11 * u)
        ..lineTo(x - 4.6 * u, by - bh * 0.7 + 11 * u)
        ..close();
      c.drawPath(arrows, _line(_mix(body, black, 0.3), 1.4 * u));
      // Scuffs and dirt near the foot.
      c.drawRect(Rect.fromLTWH(x - bw * 0.4, by - 12 * u, bw * 0.8, 8 * u), _shade(_vertical(by - 12 * u, by - 4 * u, [const Color(0x00281E14), const Color(0x38281E14)])));
      c.drawRect(Rect.fromLTWH(x - bw * 0.5 + 3 * u, by - bh + 2 * u, 2.6 * u, bh * 0.66), _solid(Color.fromRGBO(255, 255, 255, 0.10 * day)));
      // Fill level light, slowly creeping from green to red.
      final lvl = (t * 0.02 + i * 0.31) % 1;
      final led = lvl < 0.6 ? const Color(0xFF3CDC78) : (lvl < 0.85 ? const Color(0xFFFFBE3C) : const Color(0xFFFF5046));
      final pulse = 0.6 + 0.4 * math.sin(t * 3 + i);
      c.drawCircle(Offset(x + bw * 0.34, by - bh - 3 * u), 1.9 * u, _solid(led));
      _bloom(Offset(x + bw * 0.34, by - bh - 3 * u), 11 * u, _a(led, 0.55 * pulse));
    }
  }

  // ─── The truck ───────────────────────────────────────────────────────────

  double _truckX() {
    final len = 380 * u;
    final speed = 64 * u;
    final span = w + len * 2 + 120 * u;
    return ((t * speed + w * 0.15) % span) - len - 60 * u;
  }

  /// A tyre with a tread, a sidewall, a polished rim, lug nuts and a hub, turning with the road.
  void _paintWheel(double cx, double cy, double rot) {
    c.drawCircle(Offset(cx, cy), 24, _solid(const Color(0xFF0E1013)));
    // Tread blocks around the edge.
    for (var j = 0; j < 30; j++) {
      final a = j * math.pi * 2 / 30;
      c.drawCircle(Offset(cx + math.cos(a + rot) * 23.0, cy + math.sin(a + rot) * 23.0), 1.15, _solid(const Color(0xFF1C1F23)));
    }
    c.drawCircle(
      Offset(cx, cy),
      21,
      _shade(ui.Gradient.radial(Offset(cx, cy), 21, const [Color(0xFF34383D), Color(0xFF1F2226), Color(0xFF111316)], const [0, 0.6, 1])),
    );
    c.drawCircle(Offset(cx, cy), 17.5, _line(const Color(0x33FFFFFF), 0.9));
    // Rim.
    c.drawCircle(
      Offset(cx, cy),
      13.5,
      _shade(ui.Gradient.linear(Offset(cx - 13, cy - 14), Offset(cx + 13, cy + 12), const [Color(0xFFF1F4F6), Color(0xFF9AA2A9), Color(0xFF5E666D)], const [0, 0.5, 1])),
    );
    c.drawCircle(Offset(cx, cy), 10.2, _solid(const Color(0xFF424950)));
    c.drawCircle(
      Offset(cx, cy),
      9.4,
      _shade(ui.Gradient.radial(Offset(cx - 2, cy - 3), 11, const [Color(0xFFC8CFD4), Color(0xFF7C858C), Color(0xFF50575D)], const [0, 0.6, 1])),
    );
    for (var j = 0; j < 8; j++) {
      final a = rot + j * math.pi / 4;
      c.drawCircle(Offset(cx + math.cos(a) * 6.6, cy + math.sin(a) * 6.6), 1.35, _solid(const Color(0xFF2D3338)));
      c.drawCircle(Offset(cx + math.cos(a) * 6.6 - 0.3, cy + math.sin(a) * 6.6 - 0.3), 0.55, _solid(const Color(0x99FFFFFF)));
    }
    c.drawCircle(Offset(cx, cy), 3.8, _solid(const Color(0xFF2A3036)));
    c.drawCircle(Offset(cx - 0.8, cy - 0.8), 1.4, _solid(const Color(0x88FFFFFF)));
  }

  void _paintTruck() {
    final x0 = _truckX();
    final ground = roadTop + roadH * 0.46;
    // A slow, tiny sway of the suspension. A fast bob looks like a rattling tractor, a driving truck glides.
    final bob = math.sin(t * 1.6) * 0.35 * u;
    final paintCol = _mix(brand, _hex(0x0B1410), night * 0.55);
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    final lightTint = _mix(white, _hex(0xFFC890), warm);
    final lit = _mix(paintCol, lightTint, 0.24 * day);
    final dark = _mix(paintCol, black, 0.38);

    c.save();
    c.translate(x0, ground + bob);
    c.scale(u, u);

    // Contact shadows under the tyres.
    for (final cx in const [70.0, 124.0, 312.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(cx, 0.5), width: 62, height: 8), _soft(_solid(const Color(0xB0000000)), 3.0));
    }

    // Headlight beam at night.
    if (night > 0.2) {
      final f = math.min(1.0, (night - 0.2) * 1.6);
      final beam = Path()
        ..moveTo(372, -50)
        ..lineTo(760, -118)
        ..lineTo(760, 24)
        ..lineTo(372, -38)
        ..close();
      c.drawPath(
        beam,
        _mode(_shade(_horizontal(372, 740, [Color.fromRGBO(255, 244, 210, 0.5 * f), const Color(0x00FFF4D2)])), ui.BlendMode.plus),
      );
    }

    // Chassis: the frame rails, a fuel tank, an air tank and the driveshaft.
    c.drawRect(const Rect.fromLTWH(4, -38, 366, 11), _solid(const Color(0xFF15181C)));
    c.drawRect(const Rect.fromLTWH(4, -38, 366, 2), _solid(const Color(0x33FFFFFF)));
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(170, -50, 66, 20), const Radius.circular(8)),
      _shade(_vertical(-50, -30, const [Color(0xFFC3CAD0), Color(0xFF6D757C), Color(0xFF2B3036)], const [0, 0.5, 1])),
    );
    c.drawRect(const Rect.fromLTWH(184, -50, 3, 20), _solid(const Color(0xFF1B1F23)));
    c.drawRect(const Rect.fromLTWH(220, -50, 3, 20), _solid(const Color(0xFF1B1F23)));
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(138, -46, 24, 11), const Radius.circular(5)),
      _shade(_vertical(-46, -35, const [Color(0xFF8C949B), Color(0xFF3B4147)])),
    );

    // Wheel arches and rear mud flaps.
    for (final cx in const [70.0, 124.0, 312.0]) {
      c.drawCircle(Offset(cx, -24), 29, _solid(const Color(0xFF07080A)));
    }
    c.drawRect(const Rect.fromLTWH(151, -34, 5, 21), _solid(const Color(0xFF111316)));
    c.drawRect(const Rect.fromLTWH(151, -34, 1.5, 21), _solid(const Color(0x22FFFFFF)));

    // The compaction body.
    final bodyPath = Path()
      ..moveTo(2, -36)
      ..lineTo(2, -104)
      ..quadraticBezierTo(2, -131, 30, -131)
      ..lineTo(252, -131)
      ..lineTo(252, -36)
      ..close();
    c.drawPath(
      bodyPath,
      _shade(_vertical(-131, -34, [_mix(lit, white, 0.10), lit, paintCol, dark], const [0, 0.1, 0.5, 1])),
    );
    // The end lit by the sun, and the end in shade.
    c.drawPath(
      bodyPath,
      _shade(_horizontal(0, 252, shadowDx > 0 ? [Color.fromRGBO(255, 255, 255, 0.10 * day), const Color(0x00FFFFFF), Color.fromRGBO(0, 0, 0, 0.16)] : [Color.fromRGBO(0, 0, 0, 0.16), const Color(0x00FFFFFF), Color.fromRGBO(255, 255, 255, 0.10 * day)], const [0, 0.5, 1])),
    );
    // Sky reflected along the shoulder and in a soft vertical band.
    c.drawRect(const Rect.fromLTWH(10, -130, 236, 5), _solid(Color.fromRGBO(255, 255, 255, 0.34 * day + 0.08)));
    c.drawRect(const Rect.fromLTWH(104, -125, 34, 82), _shade(_horizontal(104, 138, [const Color(0x00FFFFFF), Color.fromRGBO(255, 255, 255, 0.10 * day), const Color(0x00FFFFFF)])));
    // Beltline moulding and panel seams.
    c.drawRect(const Rect.fromLTWH(4, -90, 246, 4), _solid(Color.fromRGBO(255, 255, 255, 0.14 * day + 0.04)));
    c.drawRect(const Rect.fromLTWH(4, -86, 246, 2.5), _solid(const Color(0x40000000)));
    for (var k = 0; k < 5; k++) {
      final sx = 48.0 + k * 40;
      c.drawRect(Rect.fromLTWH(sx, -129, 1.6, 90), _solid(const Color(0x40000000)));
      c.drawRect(Rect.fromLTWH(sx + 1.6, -129, 1.0, 90), _solid(Color.fromRGBO(255, 255, 255, 0.10 * day)));
    }
    // Rivets along the top edge.
    for (var k = 0; k < 24; k++) {
      c.drawCircle(Offset(14.0 + k * 10, -121), 0.9, _solid(const Color(0x33000000)));
    }
    // Road grime thrown up from the wheels.
    c.drawRect(const Rect.fromLTWH(2, -66, 250, 30), _shade(_vertical(-66, -36, const [Color(0x00302418), Color(0x66302418)])));
    for (final cx in const [70.0, 124.0]) {
      c.drawCircle(Offset(cx, -30), 38, _shade(ui.Gradient.radial(Offset(cx, -30), 38, const [Color(0x55302418), Color(0x00302418)])));
    }
    // Amber side marker lights.
    for (var k = 0; k < 4; k++) {
      final mx = 26.0 + k * 62;
      c.drawRect(Rect.fromLTWH(mx, -44, 7, 3.2), _solid(const Color(0xFFE59A1C)));
      c.drawRect(Rect.fromLTWH(mx, -44, 7, 1.0), _solid(const Color(0x66FFFFFF)));
      if (night > 0.2) _bloom(Offset(mx + 3.5, -42.5), 9, Color.fromRGBO(255, 170, 40, 0.6 * night));
    }
    // Reflective hazard stripes along the foot of the body.
    for (var k = 0; k < 24; k++) {
      final sx = 6.0 + k * 10.2;
      c.drawRect(Rect.fromLTWH(sx, -38.5, 5.1, 2.8), _solid(k % 2 == 0 ? const Color(0xFFD8392E) : const Color(0xFFEDEDE8)));
    }

    // The rear loader: a steel frame with teeth, its hydraulic ram and the tail lights.
    final hopper = Path()
      ..moveTo(-18, -84)
      ..lineTo(4, -90)
      ..lineTo(4, -36)
      ..lineTo(-13, -36)
      ..close();
    c.drawPath(hopper, _shade(_horizontal(-18, 4, const [Color(0xFF6B737A), Color(0xFF3F464C), Color(0xFF2A2F34)])));
    for (var k = 0; k < 4; k++) {
      c.drawRect(Rect.fromLTWH(-15.0 + k * 0.6, -78.0 + k * 11, 17, 3.2), _solid(const Color(0xFF1E2327)));
      c.drawRect(Rect.fromLTWH(-15.0 + k * 0.6, -78.0 + k * 11, 17, 0.8), _solid(const Color(0x40FFFFFF)));
    }
    for (var k = 0; k < 6; k++) {
      c.drawRect(Rect.fromLTWH(-17, -84.0 + k * 8.6, 4.4, 4.3), _solid(k % 2 == 0 ? const Color(0xFFE9B52A) : const Color(0xFF1A1D20)));
    }
    c.drawLine(const Offset(12, -108), const Offset(-8, -76), _line(const Color(0xFF3A4046), 6.0));
    c.drawLine(const Offset(12, -108), const Offset(-8, -76), _line(const Color(0xFFB5BDC4), 2.2));
    c.drawLine(const Offset(-2, -88), const Offset(-8, -76), _line(const Color(0xFFE6EAEC), 1.6));
    c.drawRect(const Rect.fromLTWH(-3, -72, 6, 22), _solid(const Color(0xFF1B1E22)));
    c.drawRect(const Rect.fromLTWH(-2, -71, 4, 8), _solid(const Color(0xFFE23A2E)));
    c.drawRect(const Rect.fromLTWH(-2, -62, 4, 6), _solid(const Color(0xFFE59A1C)));
    c.drawRect(const Rect.fromLTWH(-2, -55, 4, 4), _solid(const Color(0xFFEDEDE8)));
    if (night > 0.2) _bloom(const Offset(0, -67), 22, Color.fromRGBO(255, 50, 40, 0.7 * night));

    // Lettering and the tick badge, painted on the body.
    _label.paint(c, Offset(44, -70 - _label.height / 2));
    const ink = Color(0xF5FFFFFF);
    c.drawCircle(const Offset(24, -70), 10, _line(ink, 3.2));
    final tick = Path()
      ..moveTo(19, -70)
      ..lineTo(24, -64)
      ..lineTo(30, -77);
    c.drawPath(tick, _line(ink, 3.2, cap: StrokeCap.round));

    // The cab.
    final cab = Path()
      ..moveTo(258, -36)
      ..lineTo(258, -120)
      ..lineTo(322, -124)
      ..quadraticBezierTo(345, -124, 355, -101)
      ..lineTo(372, -66)
      ..lineTo(372, -36)
      ..close();
    c.drawPath(cab, _shade(_vertical(-124, -34, [_mix(lit, white, 0.14), lit, paintCol, dark], const [0, 0.14, 0.58, 1])));
    c.drawRect(const Rect.fromLTWH(262, -121, 70, 3), _solid(Color.fromRGBO(255, 255, 255, 0.30 * day + 0.06)));
    // Door seams, handle and step.
    c.drawLine(const Offset(266, -114), const Offset(266, -40), _line(const Color(0x59000000), 1.2));
    c.drawLine(const Offset(344, -96), const Offset(350, -40), _line(const Color(0x59000000), 1.2));
    c.drawLine(const Offset(266, -41), const Offset(350, -41), _line(const Color(0x59000000), 1.2));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(300, -66, 15, 3.6), const Radius.circular(1.8)), _solid(const Color(0xFFD7DCE0)));
    c.drawRect(const Rect.fromLTWH(300, -62.6, 15, 1.1), _solid(const Color(0x55000000)));
    c.drawRect(const Rect.fromLTWH(286, -33, 46, 3), _solid(const Color(0xFF16191C)));
    c.drawRect(const Rect.fromLTWH(286, -33, 46, 0.9), _solid(const Color(0x44FFFFFF)));
    // Side window: sky above, the dark cabin below, a driver, and a pale reflection.
    final glass = Path()
      ..moveTo(268, -113)
      ..lineTo(320, -115)
      ..quadraticBezierTo(333, -115, 340, -100)
      ..lineTo(354, -74)
      ..lineTo(268, -74)
      ..close();
    c.drawPath(
      glass,
      _shade(_vertical(-115, -74, [
        _mix(_mix(_sky.mid, white, 0.25), _hex(0x101820), night * 0.8),
        _mix(_mix(_sky.hor, _hex(0x2A3A4A), 0.55), _hex(0x0A1016), night * 0.8),
        _mix(_hex(0x1A2530), _hex(0x080C10), night * 0.7),
      ], const [0, 0.5, 1])),
    );
    c.save();
    c.clipPath(glass);
    c.drawCircle(const Offset(305, -96), 6.4, _solid(Color.fromRGBO(18, 22, 28, 0.82)));
    final shoulders = Path()
      ..moveTo(290, -74)
      ..quadraticBezierTo(292, -88, 305, -88)
      ..quadraticBezierTo(318, -88, 321, -74)
      ..close();
    c.drawPath(shoulders, _solid(Color.fromRGBO(18, 22, 28, 0.78)));
    c.drawRect(const Rect.fromLTWH(332, -112, 3, 40), _solid(const Color(0x66000000)));
    final streak = Path()
      ..moveTo(278, -114)
      ..lineTo(300, -114)
      ..lineTo(280, -74)
      ..lineTo(268, -74)
      ..close();
    c.drawPath(streak, _solid(Color.fromRGBO(255, 255, 255, 0.20 * day + 0.05)));
    c.restore();
    c.drawPath(glass, _line(const Color(0xFF0E1114), 2.0));
    // Mirror on its arm.
    c.drawLine(const Offset(352, -100), const Offset(346, -88), _line(const Color(0xFF1A1D20), 2.0));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(340, -96, 9, 26), const Radius.circular(2.5)), _shade(_horizontal(340, 349, const [Color(0xFF3A4046), Color(0xFF14171A)])));
    c.drawRect(const Rect.fromLTWH(341, -94, 2, 20), _solid(const Color(0x44FFFFFF)));
    // Front: bumper, grille, headlight and indicator.
    c.drawRect(const Rect.fromLTWH(362, -100, 10, 50), _shade(_horizontal(362, 372, const [Color(0xFF2E343A), Color(0xFF0F1215)])));
    for (var k = 0; k < 7; k++) {
      c.drawRect(Rect.fromLTWH(363, -96.0 + k * 6.5, 9, 1.5), _solid(const Color(0xFF9CA4AB)));
    }
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(352, -50, 26, 14), const Radius.circular(3)), _shade(_vertical(-50, -36, const [Color(0xFFB8BFC5), Color(0xFF505860), Color(0xFF1C2024)])));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(357, -80, 15, 17), const Radius.circular(4)), _solid(const Color(0xFFCDD3D8)));
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(359, -78, 12, 13), const Radius.circular(3)),
      _shade(ui.Gradient.radial(const Offset(366, -72), 9, const [Color(0xFFFFFBE8), Color(0xFFFFF0B8), Color(0xFFB59B55)], const [0, 0.5, 1])),
    );
    c.drawRect(const Rect.fromLTWH(362, -60, 9, 4), _solid(const Color(0xFFE59A1C)));
    if (night > 0.2) _bloom(const Offset(367, -72), 34, Color.fromRGBO(255, 244, 210, 0.9 * night));

    // Roof beacon with its flashing amber lens.
    final beacon = math.sin(t * 8) > 0;
    c.drawRect(const Rect.fromLTWH(290, -128, 22, 5), _solid(const Color(0xFF16191C)));
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(296, -136, 12, 9), const Radius.circular(4)),
      _solid(beacon ? const Color(0xFFFFC040) : const Color(0xFF8A5A10)),
    );
    c.drawRect(const Rect.fromLTWH(298, -134, 3, 4), _solid(const Color(0x88FFFFFF)));
    if (beacon) _bloom(const Offset(302, -132), 46, const Color(0xCCFFB020));

    // Exhaust stack in polished steel, and its smoke.
    c.drawRect(const Rect.fromLTWH(251, -158, 7, 70), _shade(_horizontal(251, 258, const [Color(0xFF59616A), Color(0xFFE8ECEF), Color(0xFF6B737B)], const [0, 0.4, 1])));
    c.drawRect(const Rect.fromLTWH(250, -160, 9, 3), _solid(const Color(0xFF2B3036)));
    for (var k = 0; k < 9; k++) {
      final q = (t * 0.7 + k / 9) % 1;
      final rr = 3.0 + q * 17;
      c.drawCircle(Offset(254 - q * 58, -162 - q * 64), rr, _soft(_solid(Color.fromRGBO(196, 202, 210, (1 - q) * 0.30)), rr * 0.5));
    }

    // Wheels, turning with the ground speed.
    final rot = x0 / (24 * u);
    for (final cx in const [70.0, 124.0, 312.0]) {
      _paintWheel(cx, -24, rot);
    }
    c.restore();
  }

  // ─── People and traffic ──────────────────────────────────────────────────

  /// Pedestrians walking the pavement, each with a real stride: the legs and the opposite arms swing together.
  void _paintPeople() {
    const shirts = <int>[0xC0392B, 0x2C5F8A, 0xD9A63A, 0x3C3C44, 0x5E8A52, 0xD8D3C6, 0x7A4E8C];
    const trousers = <int>[0x2B3240, 0x4A4F5A, 0x1E2128, 0x5A4A3A];
    const skins = <int>[0xE0B08A, 0xB07A56, 0x7A4E34, 0x5A3825];
    final k = day * (0.25 + 0.75 * sunAlt);
    for (var i = 0; i < 4; i++) {
      final dir = _hash(i + 810) > 0.5 ? 1.0 : -1.0;
      final speed = (15 + 9 * _hash(i + 811)) * u;
      final span = w + 200 * u;
      final travelled = _hash(i + 812) * span + t * speed * dir;
      final px = (((travelled % span) + span) % span) - 100 * u;
      final feet = gy + sw * (0.58 + 0.24 * _hash(i + 813));
      final hgt = (80 + 10 * _hash(i + 814)) * u;
      final phase = t * (speed / (13 * u)) * 1.25 + i * 2.1;
      final shirt = _mix(_hex(shirts[(_hash(i + 815) * shirts.length).floor()]), _hex(0x080A10), night * 0.7);
      final legs = _mix(_hex(trousers[(_hash(i + 816) * trousers.length).floor()]), _hex(0x05060A), night * 0.7);
      final skin = _mix(_hex(skins[(_hash(i + 817) * skins.length).floor()]), _hex(0x0A0806), night * 0.7);
      final hip = Offset(px, feet - hgt * 0.50);
      final shoulder = Offset(px + dir * hgt * 0.025, feet - hgt * 0.83);
      final thigh = hgt * 0.25;
      final shin = hgt * 0.25;
      final arm = hgt * 0.21;
      _groundShadow(px, feet + 1 * u, hgt * 0.9, 5 * u, 0.26 * k);
      // Far side first (darker), then the near side.
      for (var side = 0; side < 2; side++) {
        final near = side == 1;
        final swing = math.sin(phase + (near ? 0.0 : math.pi));
        final a1 = swing * 0.5;
        final knee = Offset(hip.dx + math.sin(a1) * thigh, hip.dy + math.cos(a1) * thigh);
        final a2 = a1 - (swing > 0 ? 0.0 : -swing * 0.55) - 0.1;
        final foot = Offset(knee.dx + math.sin(a2) * shin, knee.dy + math.cos(a2) * shin);
        final legCol = near ? legs : _mix(legs, const Color(0xFF000000), 0.35);
        c.drawLine(hip, knee, _line(legCol, 5.4 * u, cap: StrokeCap.round));
        c.drawLine(knee, foot, _line(legCol, 4.6 * u, cap: StrokeCap.round));
        c.drawOval(Rect.fromCenter(center: Offset(foot.dx + dir * 2.4 * u, foot.dy), width: 8.5 * u, height: 3.4 * u), _solid(_mix(const Color(0xFF16181C), const Color(0xFF000000), night * 0.5)));
        if (!near) {
          // The torso goes between the two legs, so the far arm and leg sit behind it.
          final torso = Path()
            ..moveTo(shoulder.dx - 5.2 * u, shoulder.dy)
            ..lineTo(shoulder.dx + 5.2 * u, shoulder.dy)
            ..lineTo(hip.dx + 4.4 * u, hip.dy + 2 * u)
            ..lineTo(hip.dx - 4.4 * u, hip.dy + 2 * u)
            ..close();
          // The far arm.
          final sa = -math.sin(phase + math.pi) * 0.55;
          final far = Offset(shoulder.dx + math.sin(sa) * arm * 1.9, shoulder.dy + math.cos(sa) * arm * 1.9);
          c.drawLine(shoulder, far, _line(_mix(shirt, const Color(0xFF000000), 0.35), 3.8 * u, cap: StrokeCap.round));
          c.drawPath(torso, _shade(_horizontal(shoulder.dx - 5.2 * u, shoulder.dx + 5.2 * u, shadowDx > 0 ? [_mix(shirt, const Color(0xFFFFFFFF), 0.14 * day), _mix(shirt, const Color(0xFF000000), 0.3)] : [_mix(shirt, const Color(0xFF000000), 0.3), _mix(shirt, const Color(0xFFFFFFFF), 0.14 * day)])));
        }
      }
      // The near arm, the neck, and the head with hair.
      final sa2 = math.sin(phase) * 0.55;
      final hand = Offset(shoulder.dx + math.sin(sa2) * arm * 1.9, shoulder.dy + math.cos(sa2) * arm * 1.9);
      c.drawLine(shoulder, hand, _line(shirt, 4.0 * u, cap: StrokeCap.round));
      c.drawCircle(hand, 1.9 * u, _solid(skin));
      c.drawRect(Rect.fromLTWH(shoulder.dx - 1.8 * u, shoulder.dy - 4.5 * u, 3.6 * u, 5 * u), _solid(skin));
      final head = Offset(shoulder.dx + dir * 0.8 * u, shoulder.dy - 9.4 * u);
      c.drawCircle(head, hgt * 0.062, _solid(skin));
      c.drawCircle(Offset(head.dx - dir * 1.2 * u, head.dy - 1.4 * u), hgt * 0.058, _solid(_mix(_hex(0x23190F), _hex(0x050403), night * 0.5)));
    }
  }

  /// Cars passing in the far lane, a little out of focus, with their lights on once it gets dark.
  void _paintCars() {
    const paints = <int>[0xC9CDD2, 0x8E1F2B, 0x1F2A3A, 0xE6E2D6, 0x4B6B52];
    for (var i = 0; i < 2; i++) {
      final scale = 0.95 * u;
      final len = 150 * scale;
      final speed = (96 + 24 * i) * u;
      final span = w + len * 2 + 400 * u;
      final dir = i == 0 ? -1.0 : 1.0;
      final travelled = _hash(i + 830) * span + t * speed * dir;
      final cx = (((travelled % span) + span) % span) - len - 200 * u;
      final gyCar = roadTop + roadH * 0.31 + i * roadH * 0.06;
      final body = _mix(_hex(paints[(_hash(i + 831) * paints.length).floor()]), _hex(0x080A10), night * 0.6);
      c.saveLayer(Rect.fromLTWH(-w * 0.1, gyCar - 70 * scale, w * 1.2, 100 * scale), _blurPaint(0.8 * math.max(0.7, u)));
      c.save();
      c.translate(cx, gyCar);
      c.scale(dir < 0 ? -scale : scale, scale);
      // Under the car and on the road.
      c.drawOval(Rect.fromCenter(center: const Offset(75, 1), width: 160, height: 10), _soft(_solid(const Color(0xAA000000)), 3.0));
      final hull = Path()
        ..moveTo(0, -12)
        ..lineTo(0, -24)
        ..quadraticBezierTo(2, -28, 14, -29)
        ..lineTo(40, -31)
        ..lineTo(56, -47)
        ..lineTo(108, -47)
        ..lineTo(128, -31)
        ..lineTo(146, -28)
        ..quadraticBezierTo(152, -26, 152, -18)
        ..lineTo(152, -12)
        ..close();
      c.drawPath(hull, _shade(_vertical(-47, -8, [_mix(body, const Color(0xFFFFFFFF), 0.28 * day), body, _mix(body, const Color(0xFF000000), 0.45)], const [0, 0.45, 1])));
      final win = Path()
        ..moveTo(44, -31)
        ..lineTo(58, -44)
        ..lineTo(80, -44)
        ..lineTo(80, -31)
        ..close()
        ..moveTo(84, -31)
        ..lineTo(84, -44)
        ..lineTo(106, -44)
        ..lineTo(122, -31)
        ..close();
      c.drawPath(win, _shade(_vertical(-44, -31, [_mix(_mix(_sky.mid, const Color(0xFFFFFFFF), 0.3), _hex(0x0A1016), night * 0.85), _mix(_hex(0x1D2A36), _hex(0x05080C), night * 0.8)])));
      c.drawRect(const Rect.fromLTWH(3, -29, 146, 1.6), _solid(Color.fromRGBO(255, 255, 255, 0.28 * day)));
      c.drawLine(const Offset(81, -31), const Offset(81, -12), _line(const Color(0x59000000), 1.0));
      c.drawRect(const Rect.fromLTWH(0, -13, 152, 4), _solid(const Color(0xFF15181C)));
      for (final wx in const [32.0, 120.0]) {
        c.drawCircle(Offset(wx, -11), 14, _solid(const Color(0xFF07080A)));
        c.drawCircle(Offset(wx, -11), 11.5, _solid(const Color(0xFF16181B)));
        c.drawCircle(Offset(wx, -11), 7, _shade(ui.Gradient.linear(Offset(wx - 7, -18), Offset(wx + 7, -4), const [Color(0xFFE8ECEF), Color(0xFF7C858C)])));
        for (var j = 0; j < 5; j++) {
          final a = t * speed / (11 * scale) * dir * -1.0 + j * math.pi * 2 / 5;
          c.drawLine(Offset(wx, -11), Offset(wx + math.cos(a) * 6.5, -11 + math.sin(a) * 6.5), _line(const Color(0xFF3A4046), 1.3));
        }
      }
      // Lights: white at the front, red behind, both glowing in the dark.
      c.drawRect(const Rect.fromLTWH(146, -24, 6, 4), _solid(const Color(0xFFFFF6D6)));
      c.drawRect(const Rect.fromLTWH(0, -24, 4, 4), _solid(const Color(0xFFD8281E)));
      if (night > 0.2) {
        _bloom(const Offset(150, -22), 30, Color.fromRGBO(255, 244, 210, 0.85 * night));
        _bloom(const Offset(2, -22), 24, Color.fromRGBO(255, 40, 30, 0.7 * night));
        c.drawPath(
          Path()
            ..moveTo(152, -22)
            ..lineTo(330, -48)
            ..lineTo(330, 6)
            ..close(),
          _mode(_shade(_horizontal(152, 330, [Color.fromRGBO(255, 244, 210, 0.30 * night), const Color(0x00FFF4D2)])), ui.BlendMode.plus),
        );
      }
      c.restore();
      c.restore();
    }
  }

  // ─── Air, light and the camera ───────────────────────────────────────────

  void _paintBirds() {
    if (day <= 0.3) return;
    for (var i = 0; i < 5; i++) {
      final sp = 18 + _hash(i + 80) * 14;
      final x = ((_hash(i + 81) * (w + 120) + t * sp) % (w + 120)) - 60;
      final y = gy * (0.10 + 0.26 * _hash(i + 82)) + math.sin(t * 0.7 + i) * 9;
      final wing = math.sin(t * (6 + _hash(i + 83) * 3) + i) * 4.5 * u;
      final bird = Path()
        ..moveTo(x - 8 * u, y - wing)
        ..quadraticBezierTo(x - 3.5 * u, y - wing * 0.2 - 2 * u, x, y)
        ..quadraticBezierTo(x + 3.5 * u, y - wing * 0.2 - 2 * u, x + 8 * u, y - wing);
      c.drawPath(bird, _line(Color.fromRGBO(34, 40, 48, 0.55 * day), 1.3 * u, cap: StrokeCap.round));
    }
  }

  void _paintAtmosphere() {
    // Shafts of sunlight fanning down from the sun, strongest when it is low.
    if (day > 0.3 && clockHour > 5.4 && clockHour < 19.2) {
      final shaft = (0.045 + 0.10 * warm) * day;
      final reach = gy * 1.5;
      c.save();
      c.clipRect(Rect.fromLTWH(-w * 0.1, -h * 0.1, w * 1.2, gy + h * 0.1));
      for (var k = 0; k < 7; k++) {
        final a = math.pi * (0.30 + 0.40 * (k + _hash(k + 700) * 0.6) / 7);
        final spread = 0.06 + 0.07 * _hash(k + 710);
        final p1 = Offset(sunX + math.cos(a - spread) * reach, sunY + math.sin(a - spread) * reach);
        final p2 = Offset(sunX + math.cos(a + spread) * reach, sunY + math.sin(a + spread) * reach);
        final ray = Path()
          ..moveTo(sunX, sunY)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..close();
        final pulse = 0.7 + 0.3 * math.sin(t * 0.25 + k * 1.9);
        c.drawPath(
          ray,
          _mode(
            _shade(ui.Gradient.radial(Offset(sunX, sunY), reach, [_a(_mix(_hex(0xFFF3D8), _hex(0xFFB878), warm), shaft * pulse), _a(_hex(0xFFE2B8), 0)], const [0, 1])),
            ui.BlendMode.plus,
          ),
        );
      }
      c.restore();
    }
    // Lens flare: a few faint ghosts of the sun along the line through the middle of the picture.
    if (day > 0.5 && sunAlt > 0.12 && clockHour > 6 && clockHour < 18.5) {
      const spots = <double>[0.55, 0.9, 1.35, 1.8];
      const sizes = <double>[14.0, 28.0, 10.0, 20.0];
      for (var k = 0; k < 4; k++) {
        final px = sunX + (w / 2 - sunX) * spots[k];
        final py = sunY + (gy * 0.5 - sunY) * spots[k];
        final col = k.isEven ? const Color(0xFFFFE0A8) : const Color(0xFFB8D8FF);
        _bloom(Offset(px, py), sizes[k] * u, _a(col, 0.05 * day * sunAlt));
      }
    }
    // Dust in the sunlight by day, and soft out of focus lights floating in the foreground by night.
    for (var i = 0; i < 22; i++) {
      final x = _hash(i + 90) * w + math.sin(t * 0.3 + i) * 28;
      final y = gy * (0.50 + 0.50 * _hash(i + 91)) + math.sin(t * 0.5 + i * 2) * 14 + h * 0.14 * _hash(i + 92);
      if (night > 0.35) {
        final blink = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 0.9 + i * 3));
        final r = (6 + 14 * _hash(i + 93)) * u;
        _bloom(Offset(x, y), r, Color.fromRGBO(255, 214, 150, (0.08 * blink * night).clamp(0.0, 1.0).toDouble()));
      } else {
        c.drawCircle(Offset(x, y), 1.2 * u, _solid(Color.fromRGBO(255, 255, 240, 0.20 * day)));
      }
    }
  }

  /// What a lens and a sensor add: warm light in the highlights and cool shadows, a little less colour than a drawing
  /// has, darker corners, and a fine film grain that changes every frame.
  void _paintFinish(Size size) {
    final frame = Rect.fromLTWH(0, 0, size.width, size.height);
    c.save();
    c.clipRect(frame);
    c.drawRect(
      frame,
      _mode(_shade(_vertical(0, h, [_a(_mix(_hex(0xFFE0B8), _hex(0x6E8CD0), night), 0.26), _a(_hex(0x25435C), 0.30)])), ui.BlendMode.softLight),
    );
    c.drawRect(frame, _mode(_solid(Color.fromRGBO(128, 128, 128, 0.14)), ui.BlendMode.saturation));
    c.drawRect(
      frame,
      _shade(ui.Gradient.radial(
        Offset(w / 2, h * 0.52),
        math.max(w, h) * 0.74,
        const [Color(0x00000000), Color(0x00000000), Color(0x7A000000)],
        const [0, 0.5, 1],
      )),
    );
    final n = (t * 14).floor();
    final light = <Offset>[];
    final dark = <Offset>[];
    for (var i = 0; i < 1300; i++) {
      final p = Offset(_hash(i * 2 + n * 977) * w, _hash(i * 2 + 1 + n * 977) * h);
      if (_hash(i + n * 31) > 0.5) {
        light.add(p);
      } else {
        dark.add(p);
      }
    }
    c.drawPoints(ui.PointMode.points, light, _line(const Color(0x0DFFFFFF), 1.3));
    c.drawPoints(ui.PointMode.points, dark, _line(const Color(0x14000000), 1.3));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant StreetScenePainter old) => old.brand != brand || old.hour != hour;
}
