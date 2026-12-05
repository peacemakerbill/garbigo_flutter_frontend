import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/geo/countries.dart';
import 'package:garbigo_frontend/core/geo/flag_icon.dart';
import 'package:garbigo_frontend/core/geo/search_picker.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// The flag and dialling code at the front of a phone box. Put it in the box's `prefixIcon`. It reads the number as it is
/// typed and shows the country it belongs to (Kenya while the number has no code, such as 0712...). Pressing it opens a
/// searchable list of countries, by name, code or dialling code, and writes the chosen code at the front of the number.
/// The box keeps holding the whole international number, so nothing that reads it has to change.
class PhoneCountryButton extends StatelessWidget {
  const PhoneCountryButton({super.key, required this.controller, this.compact = false});

  final TextEditingController controller;

  /// Shows the flag alone, for boxes that are tight on width.
  final bool compact;

  Future<void> _open(BuildContext context, Country shown) async {
    final iso = await showSearchPicker<String>(
      context,
      title: 'Country code',
      items: countryItems(withDial: true),
      selected: shown.iso,
      hint: 'Search a country or a code such as 254',
    );
    final country = countryByIso(iso);
    if (country != null) applyCountryToPhone(controller, country);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final shown = countryForPhone(value.text) ?? defaultCountry;
        return Tooltip(
          message: 'Country code: ${shown.name}',
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _open(context, shown),
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FlagIcon.country(shown.iso, width: 24, height: 17),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    Text(shown.dialLabel, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 14)),
                  ],
                  Icon(Icons.arrow_drop_down, size: 20, color: p.textMuted),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
