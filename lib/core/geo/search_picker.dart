import 'package:country_flags/country_flags.dart' as cf;
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/geo/countries.dart';
import 'package:garbigo_frontend/core/geo/currencies.dart';
import 'package:garbigo_frontend/core/geo/flag_icon.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';

/// One row in a searchable picker. [keywords] are extra words that find it without being shown, such as "uk" for the
/// United Kingdom or the country that uses a currency.
class PickerItem<T> {
  const PickerItem({
    required this.value,
    required this.title,
    this.subtitle,
    this.trailing,
    this.leading,
    this.keywords = '',
  });

  final T value;
  final String title;
  final String? subtitle;
  final String? trailing;
  final Widget? leading;
  final String keywords;

  String get _haystack => '$title ${subtitle ?? ''} ${trailing ?? ''} $keywords'.toLowerCase();
}

/// Countries with their flags, the common ones first. With [withDial] each row also shows its dialling code, and the
/// code can be typed to find it.
List<PickerItem<String>> countryItems({bool withDial = false}) {
  final pinned = <Country>[
    for (final iso in pinnedCountryCodes)
      if (countryByIso(iso) != null) countryByIso(iso)!,
  ];
  final rest = allCountries.where((c) => !pinnedCountryCodes.contains(c.iso));
  return [
    for (final c in [...pinned, ...rest])
      PickerItem<String>(
        value: c.iso,
        title: c.name,
        trailing: withDial ? c.dialLabel : null,
        leading: FlagIcon.country(c.iso),
        keywords: '${c.iso} ${c.dial} ${countryAliases[c.iso] ?? ''}',
      ),
  ];
}

/// One row for a country that came from the server as a code and a name.
PickerItem<String> flaggedCountryItem(String code, String name) {
  final iso = code.trim().toUpperCase();
  return PickerItem<String>(
    value: code,
    title: name,
    leading: FlagIcon.country(iso),
    keywords: '$iso ${countryAliases[iso] ?? ''}',
  );
}

String currencySearchWords(String code) {
  final flag = cf.FlagCode.fromCurrencyCode(code);
  if (flag == null) return '';
  if (flag.toLowerCase() == 'eu') return 'europe european union eurozone';
  final country = countryByIso(flag);
  if (country == null) return '';
  return '${country.name} ${countryAliases[country.iso] ?? ''}';
}

/// Currencies with the flag of the country that issues them. Typing a country finds its currency, so "kenya" finds KES.
List<PickerItem<String>> currencyItems(Iterable<String> codes) {
  return [
    for (final code in codes)
      PickerItem<String>(
        value: code,
        title: code,
        subtitle: worldCurrencyNames[code.toUpperCase()],
        leading: FlagIcon.currency(code),
        keywords: currencySearchWords(code),
      ),
  ];
}

/// A search box over a list. Typing narrows it as you go, every word has to match somewhere in the row, and Enter picks
/// the only row left. Opens as a sheet on a phone and a window on a wide screen. Returns the value picked, or null when it
/// is closed.
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required List<PickerItem<T>> items,
  T? selected,
  String hint = 'Search',
  String? description,
}) {
  final wide = MediaQuery.of(context).size.width >= 720;
  if (wide) {
    return showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
          child: _PickerBody<T>(
            title: title,
            items: items,
            selected: selected,
            hint: hint,
            description: description,
            onPick: (value) => Navigator.of(ctx).pop(value),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final media = MediaQuery.of(ctx);
      final room = (media.size.height - media.viewInsets.bottom - 90).clamp(260.0, media.size.height * 0.85).toDouble();
      return Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SizedBox(
          height: room,
          child: _PickerBody<T>(
            title: title,
            items: items,
            selected: selected,
            hint: hint,
            description: description,
            onPick: (value) => Navigator.of(ctx).pop(value),
          ),
        ),
      );
    },
  );
}

class _PickerBody<T> extends StatefulWidget {
  const _PickerBody({
    required this.title,
    required this.items,
    required this.selected,
    required this.hint,
    required this.description,
    required this.onPick,
  });

  final String title;
  final List<PickerItem<T>> items;
  final T? selected;
  final String hint;
  final String? description;
  final ValueChanged<T> onPick;

  @override
  State<_PickerBody<T>> createState() => _PickerBodyState<T>();
}

class _PickerBodyState<T> extends State<_PickerBody<T>> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<PickerItem<T>> _results() {
    final words = _query.text.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return widget.items;
    final first = <PickerItem<T>>[];
    final others = <PickerItem<T>>[];
    for (final item in widget.items) {
      final hay = item._haystack;
      if (!words.every(hay.contains)) continue;
      if (item.title.toLowerCase().startsWith(words.first) || (item.trailing ?? '').toLowerCase().contains(words.first)) {
        first.add(item);
      } else {
        others.add(item);
      }
    }
    return [...first, ...others];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final results = _results();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: p.textMuted),
              ),
            ],
          ),
        ),
        if (widget.description != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(widget.description!, style: TextStyle(color: p.textMuted, height: 1.4, fontSize: 13)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              final found = _results();
              if (found.length == 1) widget.onPick(found.first.value);
            },
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_query.clear),
                    ),
            ),
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Nothing matches "${_query.text.trim()}".',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textMuted),
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final item = results[index];
                    final chosen = item.value == widget.selected;
                    return ListTile(
                      dense: true,
                      selected: chosen,
                      leading: item.leading,
                      title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: item.subtitle == null ? null : Text(item.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: chosen
                          ? Icon(Icons.check, color: p.primary)
                          : (item.trailing == null ? null : Text(item.trailing!, style: TextStyle(color: p.textMuted, fontSize: 13))),
                      onTap: () => widget.onPick(item.value),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// A field that looks like a dropdown but opens a searchable list with flags instead of a long scrolling menu. Pass
/// [errorText] to show a problem under it.
class PickerField<T> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.helper,
    this.hint,
    this.title,
    this.prefixIcon,
    this.errorText,
    this.showSubtitle = false,
    this.enabled = true,
  });

  final String label;
  final T? value;
  final List<PickerItem<T>> items;
  final ValueChanged<T> onChanged;
  final String? helper;
  final String? hint;
  final String? title;
  final Widget? prefixIcon;
  final String? errorText;

  /// Shows the second line of the chosen row too, such as the currency name after its code.
  final bool showSubtitle;
  final bool enabled;

  PickerItem<T>? get _current {
    for (final item in items) {
      if (item.value == value) return item;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showSearchPicker<T>(
      context,
      title: title ?? label,
      items: items,
      selected: value,
      hint: 'Search $label',
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final current = _current;
    final radius = BorderRadius.circular((p.radius * 0.7).clamp(3.0, 14.0).toDouble());
    return InkWell(
      borderRadius: radius,
      onTap: enabled ? () => _open(context) : null,
      child: InputDecorator(
        isEmpty: current == null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helper,
          helperMaxLines: 3,
          errorText: errorText,
          prefixIcon: prefixIcon,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: current == null
            ? const SizedBox(height: 22)
            : Row(
                children: [
                  if (current.leading != null) ...[current.leading!, const SizedBox(width: 10)],
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: current.title,
                        style: TextStyle(color: enabled ? p.textStrong : p.textMuted, fontSize: 16),
                        children: [
                          if (showSubtitle && current.subtitle != null)
                            TextSpan(text: '  ${current.subtitle}', style: TextStyle(color: p.textMuted, fontSize: 13)),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
