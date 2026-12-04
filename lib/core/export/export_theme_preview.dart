import 'package:material_ui/material_ui.dart';

import 'package:garbigo_frontend/core/export/export_themes.dart';

/// A small drawing of a page in one theme: how the top is laid out, how the table is drawn. It is what the person looks at
/// when picking a look.
class ExportThemePreview extends CustomPainter {
  ExportThemePreview(this.theme, {required this.logo, required this.paper, required this.outline});

  final ExportTheme theme;

  /// Draw a small picture block where the logo goes.
  final bool logo;
  final Color paper;
  final Color outline;

  Color _c(int rgb) => Color(0xFF000000 | rgb);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final page = RRect.fromRectAndRadius(Rect.fromLTWH(0.5, 0.5, w - 1, h - 1), const Radius.circular(6));
    canvas.drawRRect(page, Paint()..color = paper);
    canvas.drawRRect(page, Paint()..color = outline..style = PaintingStyle.stroke..strokeWidth = 1);

    final accent = _c(theme.accent);
    final ink = _c(theme.ink);
    final muted = _c(theme.muted).withValues(alpha: 0.55);
    final rule = _c(theme.rule);
    final tint = _c(theme.tint);
    final onAccent = _c(theme.onAccent);
    const pad = 9.0;
    final inner = w - pad * 2;
    var y = pad;

    void bar(double x, double yy, double width, double height, Color color, {double radius = 1.5}) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, yy, width, height), Radius.circular(radius)), Paint()..color = color);
    }

    // Logo and names.
    if (logo) {
      bar(theme.layout == HeaderLayout.centered ? (w - 18) / 2 : pad, y, 18, 10, accent.withValues(alpha: 0.85), radius: 2);
      y += 14;
    }
    switch (theme.layout) {
      case HeaderLayout.band:
        bar(pad, y, inner, 17, accent, radius: 2);
        bar(pad + 5, y + 6, inner * 0.45, 4, onAccent);
        y += 23;
      case HeaderLayout.centered:
        bar(w * 0.28, y, w * 0.44, 5, ink);
        y += 8;
        bar(pad, y, inner, 1.2, ink);
        y += 7;
      case HeaderLayout.plain:
        bar(pad, y, inner * 0.5, 5, accent);
        y += 8;
        bar(pad, y, inner, 2, accent);
        y += 8;
    }
    bar(theme.layout == HeaderLayout.centered ? w * 0.3 : pad, y, inner * (theme.layout == HeaderLayout.centered ? 0.4 : 0.55), 2.2, muted);
    y += 8;

    // Summary box.
    bar(pad, y, inner, 12, tint, radius: 2);
    bar(pad + 4, y + 3, inner * 0.3, 2, muted);
    bar(pad + inner - 4 - inner * 0.22, y + 3, inner * 0.22, 2, ink);
    bar(pad + 4, y + 7, inner * 0.24, 2, muted);
    bar(pad + inner - 4 - inner * 0.18, y + 7, inner * 0.18, 2, ink);
    y += 17;

    // Table.
    final filledHeader = theme.look != TableLook.ruled;
    final tableTop = y;
    const headerHeight = 9.0;
    if (filledHeader) {
      bar(pad, y, inner, headerHeight, accent, radius: 1);
      for (var i = 0; i < 4; i++) {
        bar(pad + 4 + i * inner * 0.24, y + 3.2, inner * 0.14, 2.4, onAccent.withValues(alpha: 0.9));
      }
    } else {
      for (var i = 0; i < 4; i++) {
        bar(pad + 2 + i * inner * 0.24, y + 2.5, inner * 0.14, 2.4, accent);
      }
      bar(pad, y + headerHeight, inner, 1.4, accent, radius: 0);
    }
    y += headerHeight;
    const rowHeight = 8.0;
    var stripe = false;
    while (y + rowHeight < h - pad) {
      if (theme.zebra && stripe) bar(pad, y, inner, rowHeight, tint, radius: 0);
      for (var i = 0; i < 4; i++) {
        bar(pad + 4 + i * inner * 0.24, y + 3, inner * (i == 3 ? 0.12 : 0.15), 2, ink.withValues(alpha: 0.5));
      }
      if (theme.look == TableLook.grid) {
        bar(pad, y + rowHeight - 0.5, inner, 0.7, rule, radius: 0);
      } else {
        bar(pad, y + rowHeight - 0.4, inner, 0.5, rule, radius: 0);
      }
      stripe = !stripe;
      y += rowHeight;
    }
    if (theme.look == TableLook.grid) {
      final border = Paint()
        ..color = rule
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7;
      canvas.drawRect(Rect.fromLTWH(pad, tableTop, inner, y - tableTop), border);
    }
  }

  @override
  bool shouldRepaint(ExportThemePreview old) => old.theme.accent != theme.accent || old.theme.id != theme.id || old.logo != logo || old.paper != paper;
}
