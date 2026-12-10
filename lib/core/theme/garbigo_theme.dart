import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// Builds the Material theme for a palette: bundled fonts, flat buttons with a hairline, quiet fields, no elevation
/// tint and no shadows.
class GarbigoTheme {
  static final Map<String, ThemeData> _cache = {};

  static ThemeData build(GarbigoPalette palette) {
    // The fonts are part of the key: picking another font changes the palette but not its id, and a key without them
    // handed back the theme built for the old font.
    final key = '${palette.id}-${palette.brightness.name}-${palette.displayFont}-${palette.bodyFont}';
    final cached = _cache[key];
    if (cached != null) return cached;
    final built = _create(palette);
    _cache[key] = built;
    return built;
  }

  static double _corner(GarbigoPalette p) =>
      (p.radius * 0.7).clamp(2.0, 14.0).toDouble();

  static ThemeData _create(GarbigoPalette p) {
    final onSecondary = p.isDark ? const Color(0xFF0B0B0B) : Colors.white;
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.secondary,
      onSecondary: onSecondary,
      tertiary: p.tertiary,
      onTertiary: onSecondary,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.textStrong,
      onSurfaceVariant: p.textMuted,
      outline: p.outline,
      outlineVariant: p.outline,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.surfaceAlt,
      primaryContainer: p.primarySoft,
      onPrimaryContainer: p.textStrong,
    );

    final base = ThemeData(
      brightness: p.brightness,
      useMaterial3: true,
      fontFamily: p.bodyFont,
    );
    var text = base.textTheme.apply(
      bodyColor: p.textStrong,
      displayColor: p.textStrong,
      fontFamily: p.bodyFont,
    );
    TextStyle? display(TextStyle? s, FontWeight w, double spacing) => s?.copyWith(
          fontFamily: p.displayFont,
          fontWeight: w,
          letterSpacing: spacing,
        );
    text = text.copyWith(
      displayLarge: display(text.displayLarge, FontWeight.w700, -1.0),
      displayMedium: display(text.displayMedium, FontWeight.w700, -0.8),
      displaySmall: display(text.displaySmall, FontWeight.w700, -0.6),
      headlineLarge: display(text.headlineLarge, FontWeight.w700, -0.5),
      headlineMedium: display(text.headlineMedium, FontWeight.w700, -0.4),
      headlineSmall: display(text.headlineSmall, FontWeight.w700, -0.3),
      titleLarge: display(text.titleLarge, FontWeight.w700, -0.2),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );

    final corner = _corner(p);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(corner),
    );

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(corner),
          borderSide: BorderSide(color: color, width: width),
        );

    // Buttons are rounded pills, the same shape as the tabs, and stay modest in height.
    const buttonPadding = EdgeInsets.symmetric(horizontal: 22, vertical: 12);
    final buttonText = TextStyle(
      fontFamily: p.bodyFont,
      fontWeight: FontWeight.w600,
      fontSize: 14.5,
      letterSpacing: 0.1,
    );

    return base.copyWith(
      colorScheme: scheme,
      primaryColor: p.primary,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: p.surface,
      cardColor: p.surface,
      dividerColor: p.outline,
      splashFactory: InkRipple.splashFactory,
      textTheme: text,
      primaryTextTheme: text,
      iconTheme: IconThemeData(color: p.textStrong),
      dividerTheme: DividerThemeData(color: p.outline, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: p.textStrong,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: p.displayFont,
          fontWeight: FontWeight.w700,
          fontSize: 20,
          color: p.textStrong,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          padding: buttonPadding,
          shape: const StadiumBorder(),
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          elevation: 0,
          padding: buttonPadding,
          shape: const StadiumBorder(),
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textStrong,
          side: BorderSide(color: p.outline),
          padding: buttonPadding,
          shape: const StadiumBorder(),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          shape: const StadiumBorder(),
          textStyle: buttonText.copyWith(fontSize: 14),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: p.textStrong),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        labelStyle: TextStyle(color: p.textMuted),
        floatingLabelStyle: TextStyle(color: p.primary, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: tint(p.textMuted, 0.75)),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        border: border(p.outline, 1),
        enabledBorder: border(p.outline, 1),
        focusedBorder: border(p.primary, 1.6),
        errorBorder: border(p.danger, 1.2),
        focusedErrorBorder: border(p.danger, 1.6),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceAlt,
        selectedColor: p.primarySoft,
        side: BorderSide(color: p.outline),
        shape: shape,
        labelStyle: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textMuted,
        textColor: p.textStrong,
        shape: shape,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.hero,
          borderRadius: BorderRadius.circular(corner),
        ),
        textStyle: TextStyle(color: p.onHero, fontSize: 12.5),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.hero,
        contentTextStyle: TextStyle(color: p.onHero),
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      extensions: <ThemeExtension<dynamic>>[p],
    );
  }
}
