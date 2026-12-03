import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// The Garbigo mark: a waste bin with a leaf cut into it, on a flat tile. The same drawing is used for the app icons.
class GarbigoMark extends StatelessWidget {
  const GarbigoMark({
    super.key,
    this.size = 96,
    this.tile,
    this.glyph,
    this.leaf,
    this.rounded = true,
  });

  final double size;

  /// Tile colour, the theme's main accent by default.
  final Color? tile;

  /// Colour of the bin, the colour that sits on the accent by default.
  final Color? glyph;

  /// Colour of the leaf, the tile colour by default so it reads as a cut out.
  final Color? leaf;
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MarkPainter(
          tile: tile ?? p.primary,
          glyph: glyph ?? p.onPrimary,
          leaf: leaf ?? tile ?? p.primary,
          rounded: rounded,
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.tile,
    required this.glyph,
    required this.leaf,
    required this.rounded,
  });

  final Color tile;
  final Color glyph;
  final Color leaf;
  final bool rounded;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 512;
    Offset pt(double x, double y) => Offset(x * u, y * u);
    final paint = Paint()..isAntiAlias = true;

    paint.color = tile;
    final radius = rounded ? size.width * 0.22 : 0.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      paint,
    );

    void bar(double x, double y, double w, double h, double r) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x * u, y * u, w * u, h * u),
          Radius.circular(r * u),
        ),
        paint,
      );
    }

    paint.color = glyph;
    bar(120, 150, 272, 32, 14);
    bar(210, 118, 92, 42, 14);
    final body = Path()
      ..moveTo(pt(142, 200).dx, pt(142, 200).dy)
      ..lineTo(pt(370, 200).dx, pt(370, 200).dy)
      ..lineTo(pt(348, 404).dx, pt(348, 404).dy)
      ..lineTo(pt(164, 404).dx, pt(164, 404).dy)
      ..close();
    canvas.drawPath(body, paint);
    bar(164, 392, 184, 26, 12);

    // the leaf: two arcs between a tip and a base
    const tipX = 306.0;
    const tipY = 200.0;
    const baseX = 206.0;
    const baseY = 400.0;
    const dx = tipX - baseX;
    const dy = tipY - baseY;
    final ln = math.sqrt(dx * dx + dy * dy);
    final nx = -dy / ln;
    final ny = dx / ln;
    final leafPath = Path();
    const n = 40;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      final o = 62 * math.sin(math.pi * t);
      final p = pt(baseX + dx * t + nx * o, baseY + dy * t + ny * o);
      if (i == 0) {
        leafPath.moveTo(p.dx, p.dy);
      } else {
        leafPath.lineTo(p.dx, p.dy);
      }
    }
    for (var i = n; i >= 0; i--) {
      final t = i / n;
      final o = -62 * math.sin(math.pi * t);
      final p = pt(baseX + dx * t + nx * o, baseY + dy * t + ny * o);
      leafPath.lineTo(p.dx, p.dy);
    }
    leafPath.close();
    paint.color = leaf;
    canvas.drawPath(leafPath, paint);

    paint
      ..color = glyph
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(pt(206, 400), pt(278, 252), paint);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.tile != tile ||
      old.glyph != glyph ||
      old.leaf != leaf ||
      old.rounded != rounded;
}
