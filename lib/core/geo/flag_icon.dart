import 'package:country_flags/country_flags.dart' as cf;
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// A small flag. The flags are pictures that ship with the app, so they look the same on Linux, Windows, the web and
/// phones (flag emoji do not draw on Windows and need a font on Linux). A currency shows the flag of the country that
/// issues it, and a code with no flag shows a plain icon instead of a broken square.
class FlagIcon extends StatelessWidget {
  const FlagIcon.country(this.code, {super.key, this.width = 26, this.height = 18}) : currency = false;

  const FlagIcon.currency(this.code, {super.key, this.width = 26, this.height = 18}) : currency = true;

  /// A two letter country code, or a three letter currency code.
  final String? code;
  final bool currency;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final value = (code ?? '').trim();
    final known = value.isNotEmpty &&
        (currency ? cf.FlagCode.fromCurrencyCode(value) != null : cf.FlagCode.fromCountryCode(value) != null);
    if (!known) {
      return SizedBox(
        width: width,
        height: height,
        child: Icon(currency ? Icons.payments_outlined : Icons.public, size: height, color: p.textMuted),
      );
    }
    final theme = cf.ImageTheme(width: width, height: height, shape: const cf.RoundedRectangle(3));
    final flag = currency ? cf.CountryFlag.fromCurrencyCode(value, theme: theme) : cf.CountryFlag.fromCountryCode(value, theme: theme);
    return Container(
      width: width,
      height: height,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: p.outline, width: 0.6),
      ),
      child: flag,
    );
  }
}
