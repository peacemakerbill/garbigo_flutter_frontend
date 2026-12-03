import 'package:flutter/material.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

class GarbigoTheme {
  static final Map<String, ThemeData> _cache = {};

  static ThemeData build(GarbigoPalette palette) {
    final key = '${palette.id}-${palette.brightness.name}';
    final cached = _cache[key];
    if (cached != null) return cached;
    final built = _create(palette);
    _cache[key] = built;
    return built;
  }

  static ThemeData _create(GarbigoPalette p) {
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.secondary,
      onSecondary: p.isDark ? const Color(0xFF101010) : Colors.white,
      tertiary: p.tertiary,
      onTertiary: p.isDark ? const Color(0xFF101010) : Colors.white,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.textStrong,
      outline: p.outline,
    );

    final base = ThemeData(brightness: p.brightness, useMaterial3: true);
    final textTheme = base.textTheme.apply(
      bodyColor: p.textStrong,
      displayColor: p.textStrong,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(p.radius * 0.75),
    );

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(p.radius * 0.75),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      colorScheme: scheme,
      primaryColor: p.primary,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: p.surface,
      dividerColor: p.outline,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: p.textStrong),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: p.textStrong,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.primary,
          side: BorderSide(color: tint(p.primary, 0.55)),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          shape: shape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          shape: shape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tint(p.isDark ? p.surfaceAlt : p.surface, 0.78),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: TextStyle(color: p.textMuted),
        hintStyle: TextStyle(color: tint(p.textMuted, 0.8)),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        border: border(p.outline, 1),
        enabledBorder: border(p.outline, 1),
        focusedBorder: border(p.primary, 1.8),
        errorBorder: border(p.danger, 1.2),
        focusedErrorBorder: border(p.danger, 1.8),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.surfaceAlt,
        contentTextStyle: TextStyle(color: p.textStrong),
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      extensions: <ThemeExtension<dynamic>>[p],
    );
  }
}
