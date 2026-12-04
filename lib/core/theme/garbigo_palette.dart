import 'package:material_ui/material_ui.dart';

/// The ten textures. Each theme owns one, drawn by PatternPainter as fine line work on a flat page colour.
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

/// One complete look: flat page colour, panel colours, ink, accents, a solid hero colour, a texture, corner size and
/// the two bundled font families. There are no gradients anywhere in the system.
@immutable
class GarbigoPalette extends ThemeExtension<GarbigoPalette> {
  const GarbigoPalette({
    required this.id,
    required this.name,
    required this.tagline,
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.outline,
    required this.textStrong,
    required this.textMuted,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.tertiary,
    required this.hero,
    required this.onHero,
    required this.success,
    required this.warning,
    required this.danger,
    required this.pattern,
    required this.radius,
    required this.displayFont,
    required this.bodyFont,
  });

  final String id;
  final String name;
  final String tagline;
  final Brightness brightness;

  /// The flat page colour behind everything.
  final Color background;

  /// Cards and panels.
  final Color surface;

  /// Fields, chips, table stripes.
  final Color surfaceAlt;

  /// Hairlines and borders.
  final Color outline;
  final Color textStrong;
  final Color textMuted;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color tertiary;

  /// A deep solid colour for hero panels and the brand side of the sign in screen.
  final Color hero;
  final Color onHero;
  final Color success;
  final Color warning;
  final Color danger;
  final PatternKind pattern;
  final double radius;

  /// Family names declared in pubspec.yaml.
  final String displayFont;
  final String bodyFont;

  bool get isDark => brightness == Brightness.dark;

  BorderRadius get corner => BorderRadius.circular(radius);

  /// Soft wash of the main accent, for selected rows and badges.
  Color get primarySoft => tint(primary, isDark ? 0.18 : 0.12);

  /// The same palette on a light page. Screens that still use fixed light colours are shown with this.
  GarbigoPalette legacyLight() {
    if (!isDark) return this;
    return GarbigoPalette(
      id: id,
      name: name,
      tagline: tagline,
      brightness: Brightness.light,
      background: const Color(0xFFEFF2F0),
      surface: Colors.white,
      surfaceAlt: const Color(0xFFE6EBE8),
      outline: const Color(0xFFCBD3CF),
      textStrong: const Color(0xFF16191D),
      textMuted: const Color(0xFF5B6470),
      primary: primary,
      onPrimary: onPrimary,
      secondary: secondary,
      tertiary: tertiary,
      hero: hero,
      onHero: onHero,
      success: const Color(0xFF1E9E5A),
      warning: const Color(0xFFD98A00),
      danger: const Color(0xFFD23B3B),
      pattern: pattern,
      radius: radius,
      displayFont: displayFont,
      bodyFont: bodyFont,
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
    String? displayFont,
    String? bodyFont,
  }) {
    return GarbigoPalette(
      id: id,
      name: name,
      tagline: tagline,
      brightness: brightness,
      background: background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt,
      outline: outline,
      textStrong: textStrong ?? this.textStrong,
      textMuted: textMuted,
      primary: primary ?? this.primary,
      onPrimary: onPrimary,
      secondary: secondary ?? this.secondary,
      tertiary: tertiary ?? this.tertiary,
      hero: hero,
      onHero: onHero,
      success: success,
      warning: warning,
      danger: danger,
      pattern: pattern,
      radius: radius ?? this.radius,
      displayFont: displayFont ?? this.displayFont,
      bodyFont: bodyFont ?? this.bodyFont,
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
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      outline: mix(outline, other.outline),
      textStrong: mix(textStrong, other.textStrong),
      textMuted: mix(textMuted, other.textMuted),
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      secondary: mix(secondary, other.secondary),
      tertiary: mix(tertiary, other.tertiary),
      hero: mix(hero, other.hero),
      onHero: mix(onHero, other.onHero),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      pattern: base.pattern,
      radius: radius + (other.radius - radius) * t,
      displayFont: base.displayFont,
      bodyFont: base.bodyFont,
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
    tagline: 'Tidewater lines over cool mint paper',
    brightness: Brightness.light,
    background: Color(0xFFEAF1EC),
    surface: Color(0xFFFBFDFC),
    surfaceAlt: Color(0xFFE1EBE5),
    outline: Color(0xFFC6D6CC),
    textStrong: Color(0xFF0F2A22),
    textMuted: Color(0xFF566D62),
    primary: Color(0xFF0C7A5B),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF1B8FA6),
    tertiary: Color(0xFFD9962B),
    hero: Color(0xFF0A3B30),
    onHero: Color(0xFFE9F6EF),
    success: Color(0xFF1C9A5E),
    warning: Color(0xFFC98410),
    danger: Color(0xFFC8402F),
    pattern: PatternKind.waves,
    radius: 12,
    displayFont: 'PlusJakartaSans',
    bodyFont: 'Inter',
  );

  static const GarbigoPalette citrusgrove = GarbigoPalette(
    id: 'citrusgrove',
    name: 'Citrus Grove',
    tagline: 'Honeycomb cells on warm grove paper',
    brightness: Brightness.light,
    background: Color(0xFFF6EFE0),
    surface: Color(0xFFFFFCF5),
    surfaceAlt: Color(0xFFEFE6D2),
    outline: Color(0xFFDDD0B3),
    textStrong: Color(0xFF2A2111),
    textMuted: Color(0xFF7A6B4D),
    primary: Color(0xFFCC5A08),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF6E9A1E),
    tertiary: Color(0xFFE6B422),
    hero: Color(0xFF33410F),
    onHero: Color(0xFFF6F0D6),
    success: Color(0xFF4E8F1B),
    warning: Color(0xFFC98410),
    danger: Color(0xFFBF3A2B),
    pattern: PatternKind.hexagons,
    radius: 8,
    displayFont: 'Fraunces',
    bodyFont: 'DMSans',
  );

  static const GarbigoPalette nimbus = GarbigoPalette(
    id: 'nimbus',
    name: 'Nimbus',
    tagline: 'Survey contours drifting over cloud blue',
    brightness: Brightness.light,
    background: Color(0xFFE9EEF5),
    surface: Color(0xFFFBFCFE),
    surfaceAlt: Color(0xFFDEE6F1),
    outline: Color(0xFFC5D0E0),
    textStrong: Color(0xFF14213A),
    textMuted: Color(0xFF5A6B88),
    primary: Color(0xFF1F57C0),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF0E8FA3),
    tertiary: Color(0xFFE0902F),
    hero: Color(0xFF12234A),
    onHero: Color(0xFFE6EEFC),
    success: Color(0xFF1E9A62),
    warning: Color(0xFFC98410),
    danger: Color(0xFFC9402F),
    pattern: PatternKind.contours,
    radius: 6,
    displayFont: 'SpaceGrotesk',
    bodyFont: 'Inter',
  );

  static const GarbigoPalette peonyrush = GarbigoPalette(
    id: 'peonyrush',
    name: 'Peony Rush',
    tagline: 'Rising bubbles on blush paper',
    brightness: Brightness.light,
    background: Color(0xFFF7ECEE),
    surface: Color(0xFFFFFBFB),
    surfaceAlt: Color(0xFFF2E1E5),
    outline: Color(0xFFE4C9D0),
    textStrong: Color(0xFF3A1420),
    textMuted: Color(0xFF8A5A67),
    primary: Color(0xFFBE3358),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFE0704F),
    tertiary: Color(0xFF3F9486),
    hero: Color(0xFF5B1530),
    onHero: Color(0xFFFBE9EE),
    success: Color(0xFF2E9A63),
    warning: Color(0xFFC98410),
    danger: Color(0xFFC23B3B),
    pattern: PatternKind.bubbles,
    radius: 20,
    displayFont: 'DMSans',
    bodyFont: 'Inter',
  );

  static const GarbigoPalette duneglow = GarbigoPalette(
    id: 'duneglow',
    name: 'Dune Glow',
    tagline: 'Wind-carved ridges at golden hour',
    brightness: Brightness.light,
    background: Color(0xFFF1E7DA),
    surface: Color(0xFFFCF8F1),
    surfaceAlt: Color(0xFFE9DCCA),
    outline: Color(0xFFD6C4AB),
    textStrong: Color(0xFF2F2216),
    textMuted: Color(0xFF7F6A52),
    primary: Color(0xFFB04A24),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF8C7A3A),
    tertiary: Color(0xFF3F7F7A),
    hero: Color(0xFF4A2A18),
    onHero: Color(0xFFF6E8D9),
    success: Color(0xFF4C8A36),
    warning: Color(0xFFC48A14),
    danger: Color(0xFFBA3B2C),
    pattern: PatternKind.dunes,
    radius: 4,
    displayFont: 'Fraunces',
    bodyFont: 'DMSans',
  );

  static const GarbigoPalette nightbloom = GarbigoPalette(
    id: 'nightbloom',
    name: 'Night Bloom',
    tagline: 'Constellations over deep navy',
    brightness: Brightness.dark,
    background: Color(0xFF0F1424),
    surface: Color(0xFF161D31),
    surfaceAlt: Color(0xFF1D2641),
    outline: Color(0xFF2A3555),
    textStrong: Color(0xFFE8EDF8),
    textMuted: Color(0xFF93A0BD),
    primary: Color(0xFFF0B84A),
    onPrimary: Color(0xFF1B1405),
    secondary: Color(0xFF6FC3D9),
    tertiary: Color(0xFFE2735A),
    hero: Color(0xFF0A0F1D),
    onHero: Color(0xFFF3F6FC),
    success: Color(0xFF4CCB8A),
    warning: Color(0xFFF0B84A),
    danger: Color(0xFFF0715E),
    pattern: PatternKind.stars,
    radius: 14,
    displayFont: 'SpaceGrotesk',
    bodyFont: 'Inter',
  );

  static const GarbigoPalette deepcurrent = GarbigoPalette(
    id: 'deepcurrent',
    name: 'Deep Current',
    tagline: 'Flow lines in a cold ocean trench',
    brightness: Brightness.dark,
    background: Color(0xFF08181D),
    surface: Color(0xFF0E2229),
    surfaceAlt: Color(0xFF142D36),
    outline: Color(0xFF1F3F4A),
    textStrong: Color(0xFFE3F2F1),
    textMuted: Color(0xFF86AAB0),
    primary: Color(0xFF2FD0B5),
    onPrimary: Color(0xFF03231E),
    secondary: Color(0xFF5AB8E6),
    tertiary: Color(0xFFF0C35A),
    hero: Color(0xFF051014),
    onHero: Color(0xFFE3F2F1),
    success: Color(0xFF43D68C),
    warning: Color(0xFFF0C35A),
    danger: Color(0xFFF06E63),
    pattern: PatternKind.currents,
    radius: 10,
    displayFont: 'SpaceGrotesk',
    bodyFont: 'Inter',
  );

  static const GarbigoPalette voltage = GarbigoPalette(
    id: 'voltage',
    name: 'Voltage',
    tagline: 'Live traces on a black circuit board',
    brightness: Brightness.dark,
    background: Color(0xFF0B0D0A),
    surface: Color(0xFF12160F),
    surfaceAlt: Color(0xFF1A2014),
    outline: Color(0xFF2A3320),
    textStrong: Color(0xFFEAF2DC),
    textMuted: Color(0xFF98A683),
    primary: Color(0xFFC6F135),
    onPrimary: Color(0xFF142000),
    secondary: Color(0xFF35D6C4),
    tertiary: Color(0xFFFF6B3D),
    hero: Color(0xFF060803),
    onHero: Color(0xFFEAF2DC),
    success: Color(0xFF7BE06A),
    warning: Color(0xFFF2C14E),
    danger: Color(0xFFFF6B5A),
    pattern: PatternKind.circuit,
    radius: 2,
    displayFont: 'JetBrainsMono',
    bodyFont: 'Inter',
  );

  static const GarbigoPalette cinderglow = GarbigoPalette(
    id: 'cinderglow',
    name: 'Cinder Glow',
    tagline: 'Rising embers over a dark hearth',
    brightness: Brightness.dark,
    background: Color(0xFF17100D),
    surface: Color(0xFF211713),
    surfaceAlt: Color(0xFF2D1F19),
    outline: Color(0xFF43302A),
    textStrong: Color(0xFFF6E9E0),
    textMuted: Color(0xFFB79B8C),
    primary: Color(0xFFFF7A3D),
    onPrimary: Color(0xFF2A0E00),
    secondary: Color(0xFFF2B134),
    tertiary: Color(0xFFD9486B),
    hero: Color(0xFF0E0907),
    onHero: Color(0xFFF6E9E0),
    success: Color(0xFF6BCB77),
    warning: Color(0xFFF2B134),
    danger: Color(0xFFF0574F),
    pattern: PatternKind.embers,
    radius: 8,
    displayFont: 'Fraunces',
    bodyFont: 'DMSans',
  );

  static const GarbigoPalette auroraveil = GarbigoPalette(
    id: 'auroraveil',
    name: 'Aurora Veil',
    tagline: 'Curtains of light in a polar sky',
    brightness: Brightness.dark,
    background: Color(0xFF0B1519),
    surface: Color(0xFF112027),
    surfaceAlt: Color(0xFF172B33),
    outline: Color(0xFF244049),
    textStrong: Color(0xFFE6F4F0),
    textMuted: Color(0xFF88ABA9),
    primary: Color(0xFF52E0A5),
    onPrimary: Color(0xFF042316),
    secondary: Color(0xFF6FA8FF),
    tertiary: Color(0xFFC58CF2),
    hero: Color(0xFF060E11),
    onHero: Color(0xFFE6F4F0),
    success: Color(0xFF52E0A5),
    warning: Color(0xFFF0C35A),
    danger: Color(0xFFF27370),
    pattern: PatternKind.aurora,
    radius: 16,
    displayFont: 'PlusJakartaSans',
    bodyFont: 'Inter',
  );

  static const List<GarbigoPalette> all = <GarbigoPalette>[
    mintwave, citrusgrove, nimbus, peonyrush, duneglow, nightbloom, deepcurrent, voltage, cinderglow, auroraveil,
  ];

  static const GarbigoPalette fallback = mintwave;

  static GarbigoPalette byId(String? id) {
    if (id == 'aurora') return auroraveil;
    for (final palette in all) {
      if (palette.id == id) return palette;
    }
    return fallback;
  }

  static GarbigoPalette next(GarbigoPalette current) {
    final index = all.indexWhere((palette) => palette.id == current.id);
    return all[(index + 1) % all.length];
  }
}
