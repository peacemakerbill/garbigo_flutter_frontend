import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/constants/app_strings.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/garbigo_mark.dart';

/// The brand colour behind every launch screen: the native Android and iOS launch screens, the web loading page and this
/// splash all use it, so the hand over between them is one continuous screen.
const Color splashDeep = Color(0xFF0A3B30);

const Color _mist = Color(0xFFF3F8F5);
const Color _amber = Color(0xFFD9962B);

/// How long the intro takes before it is only waiting, in seconds.
const double splashIntroSeconds = 3.2;

/// The launch animation. The bin starts exactly where the native launch screen leaves it, hops awake, opens its lid and
/// catches four pieces of waste, closes the lid and sends out sensor rings while the name rises in. Everything is drawn
/// with vector paths, flat colours and no gradients. Tap anywhere to skip when [onSkip] is given.
///
/// With the system's reduce motion setting on, it draws the finished scene and does not move.
class GarbigoSplash extends StatefulWidget {
  const GarbigoSplash({super.key, this.onSkip});

  final VoidCallback? onSkip;

  @override
  State<GarbigoSplash> createState() => _GarbigoSplashState();
}

class _GarbigoSplashState extends State<GarbigoSplash> with SingleTickerProviderStateMixin {
  static const int _horizon = 600;

  // One long clock. The painter reads seconds from it, so the sensor rings can keep going for as long as the app waits.
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: _horizon));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 3.6 / _horizon;
    } else {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${AppStrings.appName}, starting',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onSkip,
        child: ColoredBox(
          color: splashDeep,
          child: LayoutBuilder(
            builder: (context, box) {
              final g = _Geometry(box.biggest);
              return Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: _ScenePainter(_clock, g)),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: g.wordmarkTop,
                    child: AnimatedBuilder(
                      animation: _clock,
                      builder: (context, _) => _Wordmark(seconds: _clock.value * _horizon, size: g.wordmarkSize),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Where everything sits for a given screen. [k] turns the 512 unit drawing of the bin into pixels.
class _Geometry {
  _Geometry(Size screen)
      : size = screen,
        binSize = math.min(math.min(screen.width * 0.7, screen.height * 0.46), 300).clamp(120.0, 300.0).toDouble() {
    k = binSize / 512 * 1.2;
    cx = screen.width / 2;
    // The centre of the bin art, halfway between the tilted lid and the wheel bottoms, sits at 45 percent of the height.
    cy = screen.height * 0.45 - 15.5 * k;
  }

  final Size size;
  final double binSize;
  late final double k;
  late final double cx;
  late final double cy;

  double get wordmarkSize => (binSize * 0.17).clamp(26.0, 46.0).toDouble();
  double get wordmarkTop => cy + (429 - 250) * k + 30;

  Offset at(double x, double y) => Offset(cx + (x - 256) * k, cy + (y - 250) * k);
}

// the scene

class _Item {
  const _Item(this.kind, this.x, this.start, this.turns, this.sway);

  final int kind;
  final double x;
  final double start;
  final double turns;
  final double sway;
}

const List<_Item> _items = [
  _Item(0, 288, 0.95, 0.35, 10),
  _Item(1, 318, 1.25, -0.5, -12),
  _Item(2, 296, 1.55, 0.8, 8),
  _Item(3, 322, 1.85, -0.3, -10),
];

const double _fall = 0.62;

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.clock, this.g) : super(repaint: clock);

  final AnimationController clock;
  final _Geometry g;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 600;
    final paint = Paint()..isAntiAlias = true;

    final hop = _hop(t);
    var lift = -16 * hop;
    for (final item in _items) {
      final since = t - (item.start + _fall);
      if (since > 0 && since < 0.25) lift += 4 * math.sin(since / 0.25 * math.pi);
    }

    _ground(canvas, paint, hop);
    _rings(canvas, paint, t);
    _wastes(canvas, paint, t);

    // The bin. The painter centres its 512 unit drawing on the middle of the size it is given.
    canvas.save();
    canvas.translate(g.cx - g.binSize / 2, g.cy - g.binSize / 2);
    BinPainter(
      body: _mist,
      cut: splashDeep,
      wheel: _mist,
      spin: _spin(t),
      lift: lift,
      lid: _lid(t),
      nudge: _push(t),
      framed: false,
    ).paint(canvas, Size(g.binSize, g.binSize));
    canvas.restore();
  }

  double _hop(double t) {
    const from = 0.15;
    const span = 0.55;
    if (t < from || t > from + span) return 0;
    return math.sin((t - from) / span * math.pi);
  }

  double _spin(double t) {
    const from = 0.15;
    const span = 0.55;
    if (t <= from) return 0;
    return Curves.easeInOut.transform(((t - from) / span).clamp(0.0, 1.0).toDouble());
  }

  double _lid(double t) {
    const closed = -9.0;
    const open = -62.0;
    if (t < 0.55) return closed;
    if (t < 0.95) return closed + (open - closed) * Curves.easeOutBack.transform((t - 0.55) / 0.4);
    if (t < 2.5) return open;
    if (t < 2.78) return open + (closed - open) * Curves.easeInCubic.transform((t - 2.5) / 0.28);
    final b = t - 2.78;
    return closed - 7 * math.exp(-9 * b) * math.sin(22 * b).abs();
  }

  double _push(double t) {
    const from = 2.9;
    const span = 0.5;
    if (t < from || t > from + span) return 0;
    return 20 * math.sin((t - from) / span * math.pi);
  }

  void _ground(Canvas canvas, Paint paint, double hop) {
    final left = g.at(96, 432);
    final right = g.at(416, 432);
    paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2.0, 5 * g.k)
      ..color = _mist.withValues(alpha: 0.14);
    canvas.drawLine(left, right, paint);
    // A flat shadow that shrinks while the bin is in the air.
    final shrink = 1 - 0.35 * hop;
    final c = g.at(256, 434);
    paint
      ..style = PaintingStyle.fill
      ..color = Colors.black.withValues(alpha: 0.16);
    canvas.drawOval(Rect.fromCenter(center: c, width: 250 * g.k * shrink, height: 16 * g.k), paint);
  }

  void _rings(Canvas canvas, Paint paint, double t) {
    const begin = 2.95;
    const period = 1.7;
    final center = g.at(266, 143);
    paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var n = 0; n < 3; n++) {
      final local = t - begin - n * 0.42;
      if (local <= 0) continue;
      final phase = (local % period) / period;
      final eased = Curves.easeOutCubic.transform(phase);
      paint
        ..strokeWidth = math.max(2.0, 7 * g.k * (1 - phase * 0.6))
        ..color = _amber.withValues(alpha: 0.55 * (1 - phase));
      canvas.drawCircle(center, g.binSize * (0.12 + 0.85 * eased), paint);
    }
  }

  void _wastes(Canvas canvas, Paint paint, double t) {
    for (final item in _items) {
      final p = ((t - item.start) / _fall).clamp(0.0, 1.0).toDouble();
      if (p <= 0 || p >= 1) continue;
      final y = (-100 + 335 * math.pow(p, 1.6)).toDouble();
      final x = item.x + item.sway * math.sin(p * math.pi);
      final fade = (p * 7).clamp(0.0, 1.0).toDouble();
      final at = g.at(x, y);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(g.k * 1.45);
      canvas.rotate(item.turns * 2 * math.pi * p + 0.4);
      _drawItem(canvas, paint, item.kind, fade);
      canvas.restore();
    }
  }

  void _drawItem(Canvas canvas, Paint paint, int kind, double alpha) {
    paint
      ..style = PaintingStyle.fill
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Color c(Color base) => base.withValues(alpha: base.a * alpha);
    RRect rr(double l, double t, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));

    switch (kind) {
      case 0: // bottle
        paint.color = c(const Color(0xFF4FB3BF));
        canvas.drawRRect(rr(-17, -8, 34, 62, 10), paint);
        canvas.drawRRect(rr(-8, -34, 16, 30, 5), paint);
        paint.color = c(const Color(0xFFE2A93B));
        canvas.drawRRect(rr(-9, -42, 18, 10, 3), paint);
        paint.color = c(_mist.withValues(alpha: 0.5));
        canvas.drawRRect(rr(-17, 10, 34, 12, 2), paint);
      case 1: // can
        paint.color = c(const Color(0xFFC9D4D1));
        canvas.drawRRect(rr(-18, -28, 36, 56, 6), paint);
        paint.color = c(const Color(0xFFE0674F));
        canvas.drawRect(const Rect.fromLTWH(-18, -6, 36, 14), paint);
        paint.color = c(const Color(0xFF9FB0AC));
        canvas.drawRRect(rr(-14, -32, 28, 6, 3), paint);
      case 2: // paper ball
        final path = Path();
        const points = 11;
        for (var i = 0; i < points; i++) {
          final a = i / points * 2 * math.pi;
          final r = i.isEven ? 25.0 : 20.0;
          final pt = Offset(r * math.cos(a), r * math.sin(a));
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        paint.color = c(_mist);
        canvas.drawPath(path, paint);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = c(const Color(0xFFB9C8C3));
        canvas.drawLine(const Offset(-12, -6), const Offset(6, 4), paint);
        canvas.drawLine(const Offset(-2, 10), const Offset(12, -2), paint);
      default: // leaf
        final leaf = Path()
          ..moveTo(0, -34)
          ..quadraticBezierTo(32, -6, 0, 34)
          ..quadraticBezierTo(-32, -6, 0, -34)
          ..close();
        paint.color = c(const Color(0xFF7CC576));
        canvas.drawPath(leaf, paint);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = c(const Color(0xFF4E9A52));
        canvas.drawLine(const Offset(0, -26), const Offset(0, 28), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) => old.g.size != g.size;
}

// the name

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.seconds, required this.size});

  final double seconds;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const name = AppStrings.appName;
    final tagline = Curves.easeOut.transform(((seconds - 2.5) / 0.6).clamp(0.0, 1.0).toDouble());
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The window can be a pixel wide for a moment while it opens, so the name scales down instead of overflowing.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < name.length; i++) _letter(p.displayFont, name[i], i),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Opacity(
          opacity: tagline,
          child: Transform.translate(
            offset: Offset(0, (1 - tagline) * 8),
            child: Text(
              'Smart waste, simply collected',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _mist.withValues(alpha: 0.72),
                fontSize: math.max(13.0, size * 0.34),
                letterSpacing: 0.4,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _letter(String? font, String ch, int i) {
    final q = ((seconds - 1.25 - i * 0.07) / 0.45).clamp(0.0, 1.0).toDouble();
    final rise = Curves.easeOutBack.transform(q);
    return Opacity(
      opacity: Curves.easeOut.transform(q),
      child: Transform.translate(
        offset: Offset(0, (1 - rise) * size * 0.7),
        child: Text(
          ch,
          style: TextStyle(
            fontFamily: font,
            fontWeight: FontWeight.w700,
            fontSize: size,
            color: _mist,
            height: 1.1,
            letterSpacing: -0.4,
          ),
        ),
      ),
    );
  }
}
