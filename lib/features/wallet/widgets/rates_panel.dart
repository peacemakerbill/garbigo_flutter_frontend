import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/flag_icon.dart';
import 'package:garbigo_frontend/core/geo/search_picker.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart' show ErrorPane;

/// The exchange rates the platform uses, with a small converter. It is shown in the wallet and in the finance and admin
/// menus. Every rate is quoted against the US dollar, because money is always kept in US dollars.
class RatesPanel extends ConsumerStatefulWidget {
  const RatesPanel({super.key, this.embedded = false});

  /// True inside a page that already scrolls, such as a wallet tab. The panel then sizes itself instead of scrolling.
  final bool embedded;

  @override
  ConsumerState<RatesPanel> createState() => _RatesPanelState();
}

class _RatesPanelState extends ConsumerState<RatesPanel> {
  final TextEditingController _amount = TextEditingController(text: '1');
  final TextEditingController _search = TextEditingController();
  String _from = 'USD';
  String _to = 'KES';

  @override
  void dispose() {
    _amount.dispose();
    _search.dispose();
    super.dispose();
  }

  static String _fmt(double? value) {
    if (value == null) return 'not available';
    if (value >= 100) return value.toStringAsFixed(2);
    if (value >= 1) return value.toStringAsFixed(4);
    return value.toStringAsFixed(6);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rates = ref.watch(currencyRatesProvider);
    return rates.when(
      loading: () => Padding(
        padding: EdgeInsets.symmetric(vertical: widget.embedded ? 30 : 0),
        child: Center(child: CircularProgressIndicator(color: p.primary)),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.all(16),
        child: ErrorPane(
          message: 'The exchange rates could not be loaded. Check that the wallet service is running.',
          onRetry: () => ref.invalidate(currencyRatesProvider),
        ),
      ),
      data: (data) => _content(p, data),
    );
  }

  Widget _content(GarbigoPalette p, CurrencyRates rates) {
    final codes = rates.codes;
    final from = codes.contains(_from) ? _from : 'USD';
    final to = codes.contains(_to) ? _to : (codes.contains('KES') ? 'KES' : 'USD');
    final needle = _search.text.trim().toLowerCase();
    final shown = [
      for (final code in codes)
        if (code != 'USD' &&
            (needle.isEmpty ||
                code.toLowerCase().contains(needle) ||
                currencyLabel(code).toLowerCase().contains(needle) ||
                currencySearchWords(code).toLowerCase().contains(needle)))
          code,
    ];
    final rows = <Widget>[
      for (var i = 0; i < shown.length; i++) ...[
        if (i > 0) Divider(height: 1, color: p.outline),
        _row(p, rates, shown[i]),
      ],
    ];
    final children = <Widget>[
        Row(
          children: [
            Expanded(
              child: Text(
                'Exchange rates',
                style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 20, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Refresh rates',
              onPressed: () => ref.invalidate(currencyRatesProvider),
              icon: Icon(Icons.refresh, color: p.textStrong),
            ),
          ],
        ),
        Text(
          'Every rate is quoted against the US dollar. Money is always kept in US dollars, and these rates turn an amount '
          'typed in another currency into dollars.',
          style: TextStyle(color: p.textMuted, height: 1.4, fontSize: 13),
        ),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Convert', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Amount', isDense: true),
                    ),
                  ),
                  _picker('From', from, codes, (v) => setState(() => _from = v)),
                  IconButton(
                    tooltip: 'Swap',
                    onPressed: () => setState(() {
                      _from = to;
                      _to = from;
                    }),
                    icon: Icon(Icons.swap_horiz, color: p.primary),
                  ),
                  _picker('To', to, codes, (v) => setState(() => _to = v)),
                ],
              ),
              const SizedBox(height: 14),
              _result(p, rates, from, to),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search by code, name or country',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: shown.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('No currency matches that.', style: TextStyle(color: p.textMuted)),
                )
              : (widget.embedded ? SizedBox(height: 440, child: ListView(children: rows)) : Column(children: rows)),
        ),
    ];
    if (widget.embedded) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 40), children: children);
  }

  Widget _picker(String label, String value, List<String> codes, ValueChanged<String> onChanged) {
    return SizedBox(
      width: 150,
      child: PickerField<String>(
        label: label,
        title: 'Choose a currency',
        value: value,
        items: currencyItems(codes),
        onChanged: onChanged,
      ),
    );
  }

  Widget _result(GarbigoPalette p, CurrencyRates rates, String from, String to) {
    final amount = double.tryParse(_amount.text.trim());
    final one = rates.convert(1, from, to);
    if (amount == null || amount <= 0) {
      return Text('Type an amount to convert.', style: TextStyle(color: p.textMuted, fontSize: 13));
    }
    final converted = rates.convert(amount, from, to);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          converted == null ? 'No rate for $from to $to right now.' : formatMoney(converted, to),
          style: TextStyle(
            color: converted == null ? p.danger : p.textStrong,
            fontFamily: p.displayFont,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text('1 $from = ${_fmt(one)} $to', style: TextStyle(color: p.textMuted, fontSize: 13)),
      ],
    );
  }

  Widget _row(GarbigoPalette p, CurrencyRates rates, String code) {
    final perUsd = rates.perUsd[code];
    final inverse = rates.convert(1, code, 'USD');
    final name = currencyNames[code];
    return InkWell(
      onTap: () => setState(() {
        _from = 'USD';
        _to = code;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            FlagIcon.currency(code),
            const SizedBox(width: 10),
            SizedBox(
              width: 48,
              child: Text(code, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: Text(
                name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textMuted, fontSize: 13),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('1 USD = ${_fmt(perUsd)} $code', style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600)),
                Text('1 $code = ${_fmt(inverse)} USD', style: TextStyle(color: p.textMuted, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
