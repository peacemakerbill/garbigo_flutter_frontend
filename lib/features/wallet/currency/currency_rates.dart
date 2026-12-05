import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

// One place for everything about currencies in the app. Money is always SAVED in USD. What changes is the currency a
// person types an amount in, and the equivalents they are shown. Every amount on screen names its currency.

/// Names for the currencies people most often pick. Any other code is shown as the code alone.
const Map<String, String> currencyNames = <String, String>{
  'USD': 'US dollar',
  'KES': 'Kenyan shilling',
  'EUR': 'Euro',
  'GBP': 'British pound',
  'UGX': 'Ugandan shilling',
  'TZS': 'Tanzanian shilling',
  'RWF': 'Rwandan franc',
  'NGN': 'Nigerian naira',
  'GHS': 'Ghanaian cedi',
  'ZAR': 'South African rand',
  'INR': 'Indian rupee',
  'AED': 'UAE dirham',
  'CAD': 'Canadian dollar',
  'AUD': 'Australian dollar',
  'JPY': 'Japanese yen',
  'CNY': 'Chinese yuan',
};

/// How much of each currency one US dollar buys. USD is always 1.
class CurrencyRates {
  const CurrencyRates(this.perUsd);

  final Map<String, double> perUsd;

  static const CurrencyRates fallback = CurrencyRates(<String, double>{'USD': 1});

  factory CurrencyRates.fromJson(Map<String, dynamic> json) {
    final raw = json['rates'];
    final rates = <String, double>{'USD': 1};
    if (raw is Map) {
      raw.forEach((key, value) {
        final number = value is num ? value.toDouble() : double.tryParse(value.toString());
        if (number != null && number > 0) rates[key.toString().toUpperCase()] = number;
      });
    }
    return CurrencyRates(rates);
  }

  bool has(String code) => perUsd.containsKey(code.toUpperCase());

  /// USD first, then KES, then the rest in alphabetical order.
  List<String> get codes {
    final rest = perUsd.keys.where((c) => c != 'USD' && c != 'KES').toList()..sort();
    return <String>['USD', if (perUsd.containsKey('KES')) 'KES', ...rest];
  }

  /// The amount in another currency, or null while a rate for either side is missing.
  double? convert(double amount, String from, String to) {
    final fromRate = perUsd[from.toUpperCase()];
    final toRate = perUsd[to.toUpperCase()];
    if (fromRate == null || toRate == null || fromRate == 0) return null;
    return amount / fromRate * toRate;
  }

  double? toUsd(double amount, String from) => convert(amount, from, 'USD');
}

String currencyLabel(String code) {
  final name = currencyNames[code.toUpperCase()];
  return name == null ? code : '$code · $name';
}

dynamic _payload(Response<dynamic> response) {
  final body = response.data;
  if (body is Map && body.containsKey('data')) return body['data'];
  return body;
}

/// The saved exchange rates, from the wallet service.
final currencyRatesProvider = FutureProvider.autoDispose<CurrencyRates>((ref) async {
  final data = _payload(await ref.watch(walletDioProvider).get('/wallet/rates'));
  return data is Map ? CurrencyRates.fromJson(Map<String, dynamic>.from(data)) : CurrencyRates.fallback;
});

/// The person's default currency: what amount fields start in. USD when they have no wallet yet or it can't be read.
final preferredCurrencyProvider = FutureProvider.autoDispose<String>((ref) async {
  try {
    final data = _payload(await ref.watch(walletDioProvider).get('/wallet'));
    final code = data is Map ? (data['preferredCurrency'] ?? '').toString().trim().toUpperCase() : '';
    return code.length == 3 ? code : 'USD';
  } catch (_) {
    return 'USD';
  }
});

/// The text under an amount field: what it comes to in [target]. Shows nothing for an empty or zero amount, and says so
/// plainly when the rate is not available.
class AmountEquivalent extends StatelessWidget {
  const AmountEquivalent({
    super.key,
    required this.controller,
    required this.currency,
    required this.rates,
    this.target = 'USD',
    this.lead = 'That is about',
  });

  final TextEditingController controller;
  final String currency;
  final CurrencyRates rates;
  final String target;
  final String lead;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final amount = double.tryParse(value.text.trim());
        if (amount == null || amount <= 0 || currency.toUpperCase() == target.toUpperCase()) {
          return const SizedBox.shrink();
        }
        final converted = rates.convert(amount, currency, target);
        final text = converted == null
            ? 'The rate for $currency to $target is not available right now.'
            : '$lead ${formatMoney(converted, target)}  (1 $target = ${_rate(rates.convert(1, target, currency))} $currency)';
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(text, style: TextStyle(color: converted == null ? p.danger : p.textMuted, fontSize: 13)),
          ),
        );
      },
    );
  }

  static String _rate(double? value) {
    if (value == null) return '?';
    return value >= 100 ? value.toStringAsFixed(2) : value.toStringAsFixed(4);
  }
}

/// An amount field with the currency it is typed in beside it, and what it comes to in [target] underneath.
class CurrencyAmountField extends StatelessWidget {
  const CurrencyAmountField({
    super.key,
    required this.controller,
    required this.currency,
    required this.onCurrencyChanged,
    required this.rates,
    this.label = 'Amount',
    this.helper,
    this.validator,
    this.target = 'USD',
    this.lead = 'That is about',
    this.choices,
  });

  final TextEditingController controller;
  final String currency;
  final ValueChanged<String> onCurrencyChanged;
  final CurrencyRates rates;
  final String label;
  final String? helper;
  final FormFieldValidator<String>? validator;
  final String target;
  final String lead;

  /// Limits the currencies on offer. Every currency with a rate is offered when this is null.
  final List<String>? choices;

  @override
  Widget build(BuildContext context) {
    final options = <String>[...(choices ?? rates.codes)];
    if (!options.contains(currency)) options.insert(0, currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: InputDecoration(
                  labelText: '$label in $currency',
                  helperText: helper,
                  helperMaxLines: 3,
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
                validator: validator,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 112,
              child: DropdownButtonFormField<String>(
                key: ValueKey<String>(currency),
                initialValue: currency,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Currency'),
                items: [
                  for (final code in options) DropdownMenuItem<String>(value: code, child: Text(code)),
                ],
                onChanged: (value) {
                  if (value != null) onCurrencyChanged(value);
                },
              ),
            ),
          ],
        ),
        AmountEquivalent(controller: controller, currency: currency, rates: rates, target: target, lead: lead),
      ],
    );
  }
}

/// Lets the person pick their default currency. Returns the code, or null if they closed it.
Future<String?> showCurrencyPicker(BuildContext context, {required String current, required CurrencyRates rates}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final p = ctx.palette;
      final codes = rates.codes;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(
                  'Default currency',
                  style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(
                  'Amount fields start in this currency, and balances show what they come to in it. Your money is always '
                  'kept in US dollars, so changing this never changes what you have.',
                  style: TextStyle(color: p.textMuted, height: 1.4, fontSize: 13),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final code in codes)
                      ListTile(
                        title: Text(currencyLabel(code)),
                        trailing: code == current ? Icon(Icons.check, color: p.primary) : null,
                        onTap: () => Navigator.of(ctx).pop(code),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
