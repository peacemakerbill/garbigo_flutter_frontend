import 'package:flutter/material.dart';

enum PatternKind {
  waves,
  hexagons,
  contours,
  bubbles,
  dunes,
  stars,
  currents,
  circuit,
  embers,
  aurora,
}

Color tint(Color color, double opacity) {
  final value = (opacity * 255).round();
  final alpha = value < 0 ? 0 : (value > 255 ? 255 : value);
  return color.withAlpha(alpha);
}

@immutable
class GarbigoPalette extends ThemeExtension<GarbigoPalette> {
  const GarbigoPalette({
    required this.id,
    required this.name,
    required this.tagline,
    required this.brightness,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.tertiary,
    required this.backdropTop,
    required this.backdropMid,
    required this.backdropBottom,
    required this.surface,
    required this.surfaceAlt,
    required this.outline,
    required this.textStrong,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.pattern,
    required this.radius,
  });

  final String id;
  final String name;
  final String tagline;
  final Brightness brightness;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color tertiary;
  final Color backdropTop;
  final Color backdropMid;
  final Color backdropBottom;
  final Color surface;
  final Color surfaceAlt;
  final Color outline;
  final Color textStrong;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final PatternKind pattern;
  final double radius;

  bool get isDark => brightness == Brightness.dark;

  LinearGradient get brandGradient => LinearGradient(
        colors: [primary, secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  GarbigoPalette legacyLight() {
    if (!isDark) return this;
    return GarbigoPalette(
      id: id,
      name: name,
      tagline: tagline,
      brightness: Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      secondary: secondary,
      tertiary: tertiary,
      backdropTop: Color.lerp(Colors.white, primary, 0.10)!,
      backdropMid: Color.lerp(Colors.white, secondary, 0.14)!,
      backdropBottom: Color.lerp(Colors.white, tertiary, 0.08)!,
      surface: Colors.white,
      surfaceAlt: const Color(0xFFF3F5F8),
      outline: const Color(0xFFD7DCE3),
      textStrong: const Color(0xFF16191D),
      textMuted: const Color(0xFF5B6470),
      success: const Color(0xFF1E9E5A),
      warning: const Color(0xFFD98A00),
      danger: const Color(0xFFD23B3B),
      pattern: pattern,
      radius: radius,
    );
  }

  @override
  GarbigoPalette copyWith({
    Color? primary,
    Color? secondary,
    Color? tertiary,
    Color? surface,
    Color? textStrong,
    double? radius,
  }) {
    return GarbigoPalette(
      id: id,
      name: name,
      tagline: tagline,
      brightness: brightness,
      primary: primary ?? this.primary,
      onPrimary: onPrimary,
      secondary: secondary ?? this.secondary,
      tertiary: tertiary ?? this.tertiary,
      backdropTop: backdropTop,
      backdropMid: backdropMid,
      backdropBottom: backdropBottom,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt,
      outline: outline,
      textStrong: textStrong ?? this.textStrong,
      textMuted: textMuted,
      success: success,
      warning: warning,
      danger: danger,
      pattern: pattern,
      radius: radius ?? this.radius,
    );
  }

  @override
  GarbigoPalette lerp(ThemeExtension<GarbigoPalette>? other, double t) {
    if (other is! GarbigoPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    final base = t < 0.5 ? this : other;
    return GarbigoPalette(
      id: base.id,
      name: base.name,
      tagline: base.tagline,
      brightness: base.brightness,
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      secondary: mix(secondary, other.secondary),
      tertiary: mix(tertiary, other.tertiary),
      backdropTop: mix(backdropTop, other.backdropTop),
      backdropMid: mix(backdropMid, other.backdropMid),
      backdropBottom: mix(backdropBottom, other.backdropBottom),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      outline: mix(outline, other.outline),
      textStrong: mix(textStrong, other.textStrong),
      textMuted: mix(textMuted, other.textMuted),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      pattern: base.pattern,
      radius: radius + (other.radius - radius) * t,
    );
  }
}

extension GarbigoPaletteContext on BuildContext {
  GarbigoPalette get palette {
    final extension = Theme.of(this).extension<GarbigoPalette>();
    return extension ?? GarbigoPalettes.fallback;
  }
}

class GarbigoPalettes {
  static const String defaultId = 'mintwave';

  static const GarbigoPalette mintwave = GarbigoPalette(
    id: 'mintwave',
    name: 'Mintwave',
    tagline: 'Fresh mint air over rolling waves',
    brightness: Brightness.light,
    primary: Color(0xFF0FA47F),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF2BC4D9),
    tertiary: Color(0xFFF2B84B),
    backdropTop: Color(0xFFE6FBF3),
    backdropMid: Color(0xFFD2F3EA),
    backdropBottom: Color(0xFFF3FDFA),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEEF9F5),
    outline: Color(0xFFC3E6DB),
    textStrong: Color(0xFF0B3B33),
    textMuted: Color(0xFF4F7A71),
    success: Color(0xFF12A15E),
    warning: Color(0xFFE09A12),
    danger: Color(0xFFD64545),
    pattern: PatternKind.waves,
    radius: 16,
  );

  static const GarbigoPalette citrusgrove = GarbigoPalette(
    id: 'citrusgrove',
    name: 'Citrus Grove',
    tagline: 'Sun ripened hexagons in orange and lime',
    brightness: Brightness.light,
    primary: Color(0xFFE8750C),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF7CB518),
    tertiary: Color(0xFFF9C80E),
    backdropTop: Color(0xFFFFF4DA),
    backdropMid: Color(0xFFFFE8BD),
    backdropBottom: Color(0xFFFFFAEE),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFFFF3E0),
    outline: Color(0xFFF2D6A8),
    textStrong: Color(0xFF3D2200),
    textMuted: Color(0xFF86683F),
    success: Color(0xFF4E9F1B),
    warning: Color(0xFFE69100),
    danger: Color(0xFFD1392B),
    pattern: PatternKind.hexagons,
    radius: 12,
  );

  static const GarbigoPalette nimbus = GarbigoPalette(
    id: 'nimbus',
    name: 'Nimbus',
    tagline: 'Cool cloud blues with drifting contours',
    brightness: Brightness.light,
    primary: Color(0xFF3B6FE0),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF7AA2F7),
    tertiary: Color(0xFF22B8CF),
    backdropTop: Color(0xFFE8EFFF),
    backdropMid: Color(0xFFD9E4FB),
    backdropBottom: Color(0xFFF6F8FF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEEF2FC),
    outline: Color(0xFFC9D6F0),
    textStrong: Color(0xFF16264D),
    textMuted: Color(0xFF5A6C94),
    success: Color(0xFF1F9D6B),
    warning: Color(0xFFDB8E0B),
    danger: Color(0xFFD8454F),
    pattern: PatternKind.contours,
    radius: 20,
  );

  static const GarbigoPalette peonyrush = GarbigoPalette(
    id: 'peonyrush',
    name: 'Peony Rush',
    tagline: 'Rose and violet bubbles on the rise',
    brightness: Brightness.light,
    primary: Color(0xFFD6336C),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFFF8FA3),
    tertiary: Color(0xFF845EF7),
    backdropTop: Color(0xFFFFECF2),
    backdropMid: Color(0xFFFFDCE7),
    backdropBottom: Color(0xFFFFF6F9),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFFFF0F5),
    outline: Color(0xFFF5C9D8),
    textStrong: Color(0xFF4A1128),
    textMuted: Color(0xFF8E5870),
    success: Color(0xFF2E9E6B),
    warning: Color(0xFFE08A0C),
    danger: Color(0xFFC62828),
    pattern: PatternKind.bubbles,
    radius: 24,
  );

  static const GarbigoPalette duneglow = GarbigoPalette(
    id: 'duneglow',
    name: 'Dune Glow',
    tagline: 'Terracotta ridges under a warm slow sun',
    brightness: Brightness.light,
    primary: Color(0xFFB4532A),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFD9A441),
    tertiary: Color(0xFF5E8C61),
    backdropTop: Color(0xFFF8EDDC),
    backdropMid: Color(0xFFEFDDC2),
    backdropBottom: Color(0xFFFCF6EC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF8EFE2),
    outline: Color(0xFFE5D2B6),
    textStrong: Color(0xFF3A2414),
    textMuted: Color(0xFF7D6650),
    success: Color(0xFF4F8A52),
    warning: Color(0xFFD9922A),
    danger: Color(0xFFB83A2E),
    pattern: PatternKind.dunes,
    radius: 10,
  );

  static const GarbigoPalette nightbloom = GarbigoPalette(
    id: 'nightbloom',
    name: 'Nightbloom',
    tagline: 'Violet skies with a twinkling constellation',
    brightness: Brightness.dark,
    primary: Color(0xFFB57BFF),
    onPrimary: Color(0xFF1A0B33),
    secondary: Color(0xFFFF5DB1),
    tertiary: Color(0xFF5EEAD4),
    backdropTop: Color(0xFF160C28),
    backdropMid: Color(0xFF22123F),
    backdropBottom: Color(0xFF0C0618),
    surface: Color(0xFF1E1236),
    surfaceAlt: Color(0xFF2A1A49),
    outline: Color(0xFF45306F),
    textStrong: Color(0xFFF3E9FF),
    textMuted: Color(0xFFB6A4D6),
    success: Color(0xFF4ADE9B),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFF6B7D),
    pattern: PatternKind.stars,
    radius: 18,
  );

  static const GarbigoPalette deepcurrent = GarbigoPalette(
    id: 'deepcurrent',
    name: 'Deep Current',
    tagline: 'Ocean floor streams in cyan and navy',
    brightness: Brightness.dark,
    primary: Color(0xFF22D3EE),
    onPrimary: Color(0xFF032530),
    secondary: Color(0xFF38BDF8),
    tertiary: Color(0xFF34D399),
    backdropTop: Color(0xFF05182A),
    backdropMid: Color(0xFF08304A),
    backdropBottom: Color(0xFF020B14),
    surface: Color(0xFF0A2438),
    surfaceAlt: Color(0xFF0F3450),
    outline: Color(0xFF1B5173),
    textStrong: Color(0xFFE0F7FF),
    textMuted: Color(0xFF8FBBD0),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFB7185),
    pattern: PatternKind.currents,
    radius: 14,
  );

  static const GarbigoPalette voltage = GarbigoPalette(
    id: 'voltage',
    name: 'Voltage',
    tagline: 'Electric yellow pulses along live circuits',
    brightness: Brightness.dark,
    primary: Color(0xFFFFE600),
    onPrimary: Color(0xFF171400),
    secondary: Color(0xFFFF7A00),
    tertiary: Color(0xFF00E5A8),
    backdropTop: Color(0xFF121212),
    backdropMid: Color(0xFF1B1B12),
    backdropBottom: Color(0xFF070707),
    surface: Color(0xFF1A1A14),
    surfaceAlt: Color(0xFF26261B),
    outline: Color(0xFF4A4A2A),
    textStrong: Color(0xFFFFFCDD),
    textMuted: Color(0xFFBDB98A),
    success: Color(0xFF00E5A8),
    warning: Color(0xFFFFB300),
    danger: Color(0xFFFF5252),
    pattern: PatternKind.circuit,
    radius: 6,
  );

  static const GarbigoPalette cinderglow = GarbigoPalette(
    id: 'cinderglow',
    name: 'Cinder Glow',
    tagline: 'Warm sparks rising from a charcoal night',
    brightness: Brightness.dark,
    primary: Color(0xFFFF6B4A),
    onPrimary: Color(0xFF2A0C05),
    secondary: Color(0xFFFFB347),
    tertiary: Color(0xFFE8505B),
    backdropTop: Color(0xFF1D110E),
    backdropMid: Color(0xFF2E1912),
    backdropBottom: Color(0xFF0F0807),
    surface: Color(0xFF2A1812),
    surfaceAlt: Color(0xFF3A2219),
    outline: Color(0xFF5F392A),
    textStrong: Color(0xFFFFEDE6),
    textMuted: Color(0xFFC9A596),
    success: Color(0xFF6ADB8C),
    warning: Color(0xFFFFC857),
    danger: Color(0xFFFF6B6B),
    pattern: PatternKind.embers,
    radius: 12,
  );

  static const GarbigoPalette aurora = GarbigoPalette(
    id: 'aurora',
    name: 'Aurora Veil',
    tagline: 'Green and violet ribbons across a polar sky',
    brightness: Brightness.dark,
    primary: Color(0xFF4ADE80),
    onPrimary: Color(0xFF04210F),
    secondary: Color(0xFF60A5FA),
    tertiary: Color(0xFFC084FC),
    backdropTop: Color(0xFF06121A),
    backdropMid: Color(0xFF0B2A33),
    backdropBottom: Color(0xFF0A0E22),
    surface: Color(0xFF0C222B),
    surfaceAlt: Color(0xFF133540),
    outline: Color(0xFF23566A),
    textStrong: Color(0xFFE8FFF3),
    textMuted: Color(0xFF93BFB0),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFACC15),
    danger: Color(0xFFF87171),
    pattern: PatternKind.aurora,
    radius: 22,
  );

  static const List<GarbigoPalette> all = [
    mintwave,
    citrusgrove,
    nimbus,
    peonyrush,
    duneglow,
    nightbloom,
    deepcurrent,
    voltage,
    cinderglow,
    aurora,
  ];

  static const GarbigoPalette fallback = mintwave;

  static GarbigoPalette byId(String? id) {
    for (final palette in all) {
      if (palette.id == id) return palette;
    }
    return fallback;
  }

  static GarbigoPalette next(GarbigoPalette current) {
    final index = all.indexWhere((p) => p.id == current.id);
    return all[(index + 1) % all.length];
  }
}
