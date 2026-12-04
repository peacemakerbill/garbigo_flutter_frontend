import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

const Color _lidAmber = Color(0xFFD9962B);
const Color _mist = Color(0xFFF3F8F5);

/// The Garbigo mark: a wheeled bin with an amber lid and a forward chevron. By default it sits on a flat tile in the
/// theme's accent. Set [plain] to draw the bin alone, on whatever is behind it. The same drawing is used for the app
/// icons (tool/app_icons.py).
class GarbigoMark extends StatelessWidget {
  const GarbigoMark({
    super.key,
    this.size = 96,
    this.tile,
    this.glyph,
    this.leaf,
    this.rounded = true,
    this.plain = false,
  });

  final double size;

  /// Tile colour, the theme's main accent by default.
  final Color? tile;

  /// Colour of the bin body and wheels, near white by default.
  final Color? glyph;

  /// Colour of the chevron and wheel hubs, the tile colour by default so they read as cut outs.
  final Color? leaf;
  final bool rounded;

  /// Draw only the bin, with no tile. The bin turns the accent colour so it shows on a light background.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tileColor = tile ?? p.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: BinPainter(
          tile: plain ? null : tileColor,
          body: glyph ?? (plain ? tileColor : _mist),
          cut: leaf ?? (plain ? p.surface : tileColor),
          wheel: glyph ?? (plain ? tileColor : _mist),
          rounded: rounded,
        ),
      ),
    );
  }
}

/// Draws the bin. [spin] turns the wheels (0 to 1 is one turn), [lift] raises the bin by a few units, [lid] tilts the
/// lid in degrees and [nudge] slides the chevron to the right. All four are zero for the still mark.
class BinPainter extends CustomPainter {
  const BinPainter({
    required this.body,
    required this.cut,
    required this.wheel,
    this.tile,
    this.rounded = true,
    this.spin = 0,
    this.lift = 0,
    this.lid = -9,
    this.nudge = 0,
    this.framed = true,
  });

  final Color? tile;
  final Color body;
  final Color cut;
  final Color wheel;
  final bool rounded;
  final double spin;
  final double lift;
  final double lid;
  final double nudge;

  /// True places the bin the way the app icon does, with room around it. False crops tightly for the loader.
  final bool framed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;
    if (tile != null) {
      paint.color = tile!;
      final r = rounded ? size.width * 0.22 : 0.0;
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r)), paint);
    }

    canvas.save();
    final u = size.width / 512;
    // The tile version leaves room around the bin, the loader crops to the bin.
    final scale = framed ? 0.9 : 1.2;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(u * scale);
    canvas.translate(-256, (framed ? -267 : -250) + lift);

    // wheels
    for (final wx in const [196.0, 316.0]) {
      canvas.save();
      canvas.translate(wx, 402);
      canvas.rotate(spin * 2 * math.pi);
      paint
        ..style = PaintingStyle.fill
        ..color = wheel;
      canvas.drawCircle(Offset.zero, 27, paint);
      paint.color = cut;
      canvas.drawCircle(Offset.zero, 10, paint);
      if (spin != 0) {
        paint
          ..color = cut
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-19, 0), const Offset(19, 0), paint);
        paint.style = PaintingStyle.fill;
      }
      canvas.restore();
    }

    // body
    final bodyPath = Path()
      ..moveTo(150, 204)
      ..lineTo(362, 204)
      ..quadraticBezierTo(372, 204, 371, 214)
      ..lineTo(348, 384)
      ..quadraticBezierTo(346, 398, 332, 398)
      ..lineTo(180, 398)
      ..quadraticBezierTo(166, 398, 164, 384)
      ..lineTo(141, 214)
      ..quadraticBezierTo(140, 204, 150, 204)
      ..close();
    paint
      ..style = PaintingStyle.fill
      ..color = body;
    canvas.drawPath(bodyPath, paint);

    // chevron
    canvas.save();
    canvas.translate(nudge, 0);
    final chevron = Path()
      ..moveTo(232, 254)
      ..lineTo(286, 302)
      ..lineTo(232, 350);
    paint
      ..style = PaintingStyle.stroke
      ..color = cut
      ..strokeWidth = 36
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(chevron, paint);
    canvas.restore();

    // lid
    canvas.save();
    canvas.translate(140, 190);
    canvas.rotate(lid * math.pi / 180);
    canvas.translate(-140, -190);
    paint
      ..style = PaintingStyle.fill
      ..color = _lidAmber;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(132, 150, 262, 40), const Radius.circular(16)), paint);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(226, 128, 80, 30), const Radius.circular(13)), paint);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BinPainter old) =>
      old.tile != tile ||
      old.body != body ||
      old.cut != cut ||
      old.wheel != wheel ||
      old.rounded != rounded ||
      old.spin != spin ||
      old.lift != lift ||
      old.lid != lid ||
      old.nudge != nudge;
}

/// The animated mark for loading: the bin rolls, bobs, the lid rocks and the chevron pushes forward. One loop is 1.8
/// seconds, like the animated logo in the README.
class GarbigoLoader extends StatefulWidget {
  const GarbigoLoader({super.key, this.size = 72, this.onDark = false});

  final double size;

  /// Draw for a dark background: a light bin instead of the green one.
  final bool onDark;

  @override
  State<GarbigoLoader> createState() => _GarbigoLoaderState();
}

class _GarbigoLoaderState extends State<GarbigoLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bin = widget.onDark ? _mist : p.primary;
    final hub = widget.onDark ? p.hero : p.surface;
    return Semantics(
      label: 'Loading',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            // Two bobs per loop.
            final bob = -5 * (0.5 - 0.5 * math.cos(4 * math.pi * t));
            // The lid rocks between -9 and -21 degrees, twice per loop.
            final lid = -9 - 12 * (0.5 - 0.5 * math.cos(4 * math.pi * t));
            // The chevron pushes right in the first half, then settles.
            final push = t < 0.2778
                ? 20 * Curves.easeOutCubic.transform(t / 0.2778)
                : t < 0.5556
                    ? 20 * (1 - Curves.easeInOut.transform((t - 0.2778) / 0.2778))
                    : 0.0;
            return CustomPaint(
              painter: BinPainter(
                body: bin,
                cut: hub,
                wheel: widget.onDark ? _mist : const Color(0xFF0A3B30),
                spin: t,
                lift: bob,
                lid: lid,
                nudge: push,
                framed: false,
              ),
            );
          },
        ),
      ),
    );
  }
}
