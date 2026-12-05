import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

enum _Method { mpesa, pochi, paypal, bank }

extension on _Method {
  String get label {
    switch (this) {
      case _Method.mpesa:
        return 'M-Pesa';
      case _Method.pochi:
        return 'Pochi la Biashara';
      case _Method.paypal:
        return 'PayPal';
      case _Method.bank:
        return 'Bank';
    }
  }

  IconData get icon {
    switch (this) {
      case _Method.mpesa:
        return Icons.phone_android;
      case _Method.pochi:
        return Icons.storefront_outlined;
      case _Method.paypal:
        return Icons.paypal;
      case _Method.bank:
        return Icons.account_balance_outlined;
    }
  }

  /// What the wallet service is told.
  String get provider {
    switch (this) {
      case _Method.mpesa:
        return 'MPESA';
      case _Method.pochi:
        return 'POCHI';
      case _Method.paypal:
        return 'PAYPAL';
      case _Method.bank:
        return 'STRIPE';
    }
  }

  /// The currency the money really arrives in.
  String get payoutCurrency => (this == _Method.mpesa || this == _Method.pochi) ? 'KES' : 'USD';

  String get hint {
    switch (this) {
      case _Method.mpesa:
        return 'Sent to your M-Pesa number, which receives Kenyan shillings.';
      case _Method.pochi:
        return 'Sent to your Pochi la Biashara number, which receives Kenyan shillings.';
      case _Method.paypal:
        return 'Sent to your PayPal email in US dollars.';
      case _Method.bank:
        return 'Sent in US dollars to the bank account linked to your wallet.';
    }
  }
}

/// Take money out of the wallet. The amount is typed in any currency, starting with the person's default, and the wallet
/// is charged the US dollar equivalent. A small fee is added on top, and the wallet is only charged once the payout is
/// confirmed.
class WithdrawPanel extends ConsumerStatefulWidget {
  const WithdrawPanel({super.key, required this.wallet});

  final WalletInfo wallet;

  @override
  ConsumerState<WithdrawPanel> createState() => _WithdrawPanelState();
}

class _WithdrawPanelState extends ConsumerState<WithdrawPanel> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _destination = TextEditingController();
  final _note = TextEditingController();
  _Method _method = _Method.mpesa;
  String? _currency;
  String? _outcome;
  bool _outcomeOk = false;

  @override
  void initState() {
    super.initState();
    _destination.text = _savedDestination(_method) ?? '';
  }

  @override
  void dispose() {
    _amount.dispose();
    _destination.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _savedDestination(_Method method) {
    switch (method) {
      case _Method.mpesa:
        return widget.wallet.mpesaPhone;
      case _Method.pochi:
        return widget.wallet.pochiPhone ?? widget.wallet.mpesaPhone;
      case _Method.paypal:
        return widget.wallet.paypalEmail;
      case _Method.bank:
        return null;
    }
  }

  bool get _needsDestination => _method != _Method.bank;

  void _pick(_Method method) {
    setState(() {
      _method = method;
      _destination.text = _savedDestination(method) ?? '';
      _outcome = null;
    });
  }

  String? _validDestination(String? value) {
    final text = (value ?? '').trim();
    if (_method == _Method.paypal) {
      return text.contains('@') ? null : 'Enter the PayPal email to pay';
    }
    return text.length >= 9 ? null : 'Enter the phone number that receives the money';
  }

  Future<void> _submit(String currency) async {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(walletProvider.notifier);

    if (_needsDestination) {
      final typed = _destination.text.trim();
      final saved = _savedDestination(_method) ?? '';
      // The wallet service only ever pays a destination saved on the wallet, so a new or changed one is saved first.
      if (typed != saved || _method == _Method.paypal) {
        final error = await switch (_method) {
          _Method.mpesa => notifier.savePayoutDestination('/wallet/mpesa-phone', 'mpesaPhoneNumber', typed),
          _Method.pochi => notifier.savePayoutDestination('/wallet/pochi-phone', 'pochiPhoneNumber', typed),
          _ => notifier.savePayoutDestination('/wallet/paypal-email', 'paypalEmail', typed),
        };
        if (!mounted) return;
        if (error != null) {
          setState(() {
            _outcome = error;
            _outcomeOk = false;
          });
          Helpers.showToast(error, isError: true);
          return;
        }
      }
    }

    final result = await notifier.withdraw(
      provider: _method.provider,
      amount: double.parse(_amount.text.trim()),
      currency: currency,
      remarks: _note.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _outcome = result.message.isEmpty
          ? (result.success ? 'Withdrawal requested' : 'Withdrawal failed')
          : result.message;
      _outcomeOk = result.success;
    });
    Helpers.showToast(_outcome!, isError: !result.success);
    if (result.success) {
      _amount.clear();
      _note.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final busy = ref.watch(walletProvider.select((s) => s.busy));
    final rates = ref.watch(currencyRatesProvider).value ?? CurrencyRates.fallback;
    final wallet = widget.wallet;
    final currency = _currency ?? wallet.preferredCurrency;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Withdraw',
          subtitle: 'Type the amount in any currency. Your wallet is charged the US dollar equivalent, plus a small fee.',
        ),
        const SizedBox(height: 18),
        if (wallet.isFrozen)
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: InfoBanner(
              message: 'Your wallet is frozen, so withdrawals are switched off.',
              icon: Icons.lock_outline,
            ),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final method in _Method.values)
              ChoiceChip(
                avatar: Icon(method.icon, size: 18, color: method == _method ? p.onPrimary : p.textMuted),
                label: Text(method.label),
                selected: method == _method,
                selectedColor: p.primary,
                labelStyle: TextStyle(
                  color: method == _method ? p.onPrimary : p.textStrong,
                  fontWeight: FontWeight.w600,
                ),
                showCheckmark: false,
                onSelected: (_) => _pick(method),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(_method.hint, style: TextStyle(color: p.textMuted, fontSize: 13)),
        const SizedBox(height: 18),
        Form(
          key: _formKey,
          child: Column(
            children: [
              if (_needsDestination) ...[
                TextFormField(
                  controller: _destination,
                  keyboardType: _method == _Method.paypal ? TextInputType.emailAddress : TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: _method == _Method.paypal ? 'PayPal email' : 'Phone number that receives the money',
                    hintText: _method == _Method.paypal ? 'you@example.com' : '2547XXXXXXXX',
                    prefixIcon: _method == _Method.paypal
                        ? const Icon(Icons.alternate_email)
                        : PhoneCountryButton(controller: _destination),
                  ),
                  validator: _validDestination,
                ),
                if (_method != _Method.paypal) SafaricomNameCheck(controller: _destination),
                const SizedBox(height: 14),
              ],
              CurrencyAmountField(
                controller: _amount,
                currency: currency,
                rates: rates,
                label: 'Amount',
                target: _method.payoutCurrency,
                lead: 'The recipient gets about',
                onCurrencyChanged: (code) => setState(() => _currency = code),
                validator: (value) {
                  final amount = double.tryParse((value ?? '').trim());
                  if (amount == null || amount <= 0) return 'Enter an amount above zero';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _note,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  prefixIcon: Icon(Icons.notes),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Your balance is ${formatMoney(wallet.balance, wallet.currency)}. The wallet is charged in US dollars, once the '
          'payout is confirmed.',
          style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: (busy || wallet.isFrozen) ? null : () => _submit(currency),
            icon: busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: p.onPrimary),
                  )
                : const Icon(Icons.north_east),
            label: Text('Withdraw to ${_method.label}'),
          ),
        ),
        if (_outcome != null) ...[
          const SizedBox(height: 16),
          InfoBanner(
            message: _outcome!,
            icon: _outcomeOk ? Icons.check_circle_outline : Icons.error_outline,
            tone: _outcomeOk ? p.success : p.danger,
          ),
        ],
      ],
    );
  }
}
