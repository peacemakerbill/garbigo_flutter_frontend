import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// A font choice. [display] is used for headings and [body] for text. A choice with no families keeps whatever the
/// current theme brings, and [system] uses the font the device already has.
class FontOption {
  const FontOption({required this.id, required this.name, required this.note, this.body, this.display});

  final String id;
  final String name;
  final String note;
  final String? body;
  final String? display;

  /// The font family name Flutter treats as the platform's own font.
  static const String platformFamily = 'sans-serif';

  static const List<FontOption> all = <FontOption>[
    FontOption(id: 'theme', name: 'Theme default', note: 'The type that comes with the theme you picked'),
    FontOption(id: 'jakarta', name: 'Jakarta', note: 'Plus Jakarta Sans, friendly and modern', body: 'PlusJakartaSans', display: 'PlusJakartaSans'),
    FontOption(id: 'plex', name: 'IBM Plex', note: 'Condensed headings, engineered and compact', body: 'IBMPlexSans', display: 'IBMPlexSansCondensed'),
    FontOption(id: 'inter', name: 'Inter', note: 'Neutral and crisp', body: 'Inter', display: 'Inter'),
    FontOption(id: 'grotesk', name: 'Grotesk', note: 'Space Grotesk headings over DM Sans', body: 'DMSans', display: 'SpaceGrotesk'),
    FontOption(id: 'editorial', name: 'Editorial', note: 'Fraunces headings over Source Sans', body: 'SourceSans3', display: 'Fraunces'),
    FontOption(id: 'serif', name: 'Book', note: 'Source Serif throughout, for long reading', body: 'SourceSerif4', display: 'SourceSerif4'),
    FontOption(id: 'legible', name: 'Legible', note: 'Atkinson Hyperlegible, built for easy reading', body: 'AtkinsonHyperlegible', display: 'AtkinsonHyperlegible'),
    FontOption(id: 'mono', name: 'Mono', note: 'JetBrains Mono everywhere', body: 'JetBrainsMono', display: 'JetBrainsMono'),
    FontOption(id: 'system', name: 'System', note: 'The font your device already uses', body: platformFamily, display: platformFamily),
  ];

  static FontOption byId(String? id) => all.firstWhere((f) => f.id == id, orElse: () => all.first);

  bool get followsTheme => body == null;
}

/// How the menu is laid out. Automatic puts a side menu on wide windows and a bottom bar on narrow ones.
enum NavStyle {
  auto('Automatic', 'Side menu on wide windows, bottom bar on phones'),
  side('Side menu', 'Always a menu down the left side'),
  bottom('Bottom bar', 'Always a bar along the bottom');

  const NavStyle(this.label, this.note);

  final String label;
  final String note;

  static NavStyle byName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => auto);
}

/// What the person picked for type and menu. The colour theme has its own controller.
class Appearance {
  const Appearance({this.fontId = 'theme', this.navStyle = NavStyle.auto, this.textScale = 1.0});

  final String fontId;
  final NavStyle navStyle;

  /// How much larger or smaller all text is, from [minTextScale] to [maxTextScale]. 1 is the normal size.
  final double textScale;

  static const double minTextScale = 0.8;
  static const double maxTextScale = 1.6;

  FontOption get font => FontOption.byId(fontId);

  Appearance copyWith({String? fontId, NavStyle? navStyle, double? textScale}) => Appearance(
        fontId: fontId ?? this.fontId,
        navStyle: navStyle ?? this.navStyle,
        textScale: textScale ?? this.textScale,
      );

  /// The palette with the chosen font laid over it.
  GarbigoPalette apply(GarbigoPalette palette) {
    final f = font;
    if (f.followsTheme) return palette;
    return palette.copyWith(displayFont: f.display, bodyFont: f.body);
  }
}

class AppearanceController extends StateNotifier<Appearance> {
  AppearanceController() : super(const Appearance()) {
    _restore();
  }

  static const String _fontKey = 'garbigo.appearance.font';
  static const String _navKey = 'garbigo.appearance.nav';
  static const String _scaleKey = 'garbigo.appearance.textScale';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = Appearance(
        fontId: FontOption.byId(prefs.getString(_fontKey)).id,
        navStyle: NavStyle.byName(prefs.getString(_navKey)),
        textScale: _clampScale(prefs.getDouble(_scaleKey) ?? 1.0),
      );
    } catch (_) {}
  }

  Future<void> setFont(String id) async {
    state = state.copyWith(fontId: FontOption.byId(id).id);
    await _save();
  }

  static double _clampScale(double value) =>
      value.clamp(Appearance.minTextScale, Appearance.maxTextScale).toDouble();

  Future<void> setTextScale(double value) async {
    state = state.copyWith(textScale: _clampScale(double.parse(value.toStringAsFixed(2))));
    await _save();
  }

  Future<void> setNavStyle(NavStyle style) async {
    state = state.copyWith(navStyle: style);
    await _save();
  }

  Future<void> reset() async {
    state = const Appearance();
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_fontKey, state.fontId);
      await prefs.setString(_navKey, state.navStyle.name);
      await prefs.setDouble(_scaleKey, state.textScale);
    } catch (_) {}
  }
}

final appearanceProvider = StateNotifierProvider<AppearanceController, Appearance>((ref) => AppearanceController());
