import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/countries.dart';
import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/wallet/models/linked_models.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/linked_provider.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

/// The payment services money can be taken out through, named as they are called.
enum _Gateway { mpesa, stripe, paypal, flutterwave, nowpayments }

/// M-Pesa and Pochi la Biashara are both Safaricom, so they share one tab and this picks between them.
enum _Safaricom { mpesa, pochi }

extension on _Gateway {
  String get label {
    switch (this) {
      case _Gateway.mpesa:
        return 'M-Pesa & Pochi';
      case _Gateway.stripe:
        return 'Stripe';
      case _Gateway.paypal:
        return 'PayPal';
      case _Gateway.flutterwave:
        return 'Flutterwave';
      case _Gateway.nowpayments:
        return 'NOWPayments';
    }
  }

  IconData get icon {
    switch (this) {
      case _Gateway.mpesa:
        return Icons.phone_android;
      case _Gateway.stripe:
        return Icons.credit_card;
      case _Gateway.paypal:
        return Icons.paypal;
      case _Gateway.flutterwave:
        return Icons.cell_tower;
      case _Gateway.nowpayments:
        return Icons.currency_bitcoin;
    }
  }
}

/// Take money out of the wallet. The amount is typed in any currency, starting with the person's default, and the wallet
/// is charged the US dollar equivalent. A small fee is added on top, and the wallet is only charged once the payout is
/// confirmed.
class WithdrawPanel extends ConsumerStatefulWidget {
  const WithdrawPanel({super.key, required this.wallet, this.onOpenLinked});

  final WalletInfo wallet;

  /// Opens the Accounts tab, for services that must be linked before they can pay out.
  final VoidCallback? onOpenLinked;

  @override
  ConsumerState<WithdrawPanel> createState() => _WithdrawPanelState();
}

class _WithdrawPanelState extends ConsumerState<WithdrawPanel> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _destination = TextEditingController();
  final _beneficiary = TextEditingController();
  final _note = TextEditingController();
  final _code = TextEditingController();

  _Gateway _gateway = _Gateway.mpesa;
  _Safaricom _safaricom = _Safaricom.mpesa;
  String _network = kFlutterwaveNetworks.first;
  String _coin = kCryptoCoins.first;
  String? _currency;
  String? _outcome;
  bool _outcomeOk = false;

  /// Set after a crypto payout was created and is waiting for its verification code.
  String? _cryptoId;

  @override
  void initState() {
    super.initState();
    _destination.text = _savedDestination() ?? '';
  }

  @override
  void dispose() {
    _amount.dispose();
    _destination.dispose();
    _beneficiary.dispose();
    _note.dispose();
    _code.dispose();
    super.dispose();
  }

  String? _savedDestination() {
    switch (_gateway) {
      case _Gateway.mpesa:
        // A Pochi payout goes only to the Pochi number. It never falls back to the M-Pesa number.
        return phoneForBox(_safaricom == _Safaricom.mpesa ? widget.wallet.mpesaPhone : widget.wallet.pochiPhone);
      case _Gateway.paypal:
        return widget.wallet.paypalEmail;
      case _Gateway.flutterwave:
        return phoneForBox(ref.read(linkedProvider).flutterwave.phone);
      case _Gateway.stripe:
      case _Gateway.nowpayments:
        return null;
    }
  }

  bool get _isPhone => _gateway == _Gateway.mpesa || _gateway == _Gateway.flutterwave;

  void _pick(_Gateway gateway) {
    setState(() {
      _gateway = gateway;
      _destination.text = _savedDestination() ?? '';
      if (gateway == _Gateway.flutterwave) {
        final network = ref.read(linkedProvider).flutterwave.network;
        if (network != null && kFlutterwaveNetworks.contains(network)) _network = network;
      }
      _outcome = null;
      _cryptoId = null;
    });
  }

  void _pickSafaricom(_Safaricom which) {
    setState(() {
      _safaricom = which;
      _destination.text = _savedDestination() ?? '';
      _outcome = null;
    });
  }

  /// What the wallet service is told.
  String get _providerName {
    switch (_gateway) {
      case _Gateway.mpesa:
        return _safaricom == _Safaricom.pochi ? 'POCHI' : 'MPESA';
      case _Gateway.stripe:
        return 'STRIPE';
      case _Gateway.paypal:
        return 'PAYPAL';
      case _Gateway.flutterwave:
        return 'FLUTTERWAVE';
      case _Gateway.nowpayments:
        return 'NOWPAYMENTS';
    }
  }

  String _payoutCurrency(String typed) {
    switch (_gateway) {
      case _Gateway.mpesa:
        return 'KES';
      case _Gateway.flutterwave:
        return typed;
      case _Gateway.stripe:
      case _Gateway.paypal:
      case _Gateway.nowpayments:
        return 'USD';
    }
  }

  /// Why the chosen service has nothing linked yet, or null when it has. Stripe says so in its own banner below.
  String? _notLinkedMessage(WalletInfo wallet, LinkedState linked) {
    switch (_gateway) {
      case _Gateway.mpesa:
        final hasMpesa = (wallet.mpesaPhone ?? '').isNotEmpty;
        final hasPochi = (wallet.pochiPhone ?? '').isNotEmpty;
        if (_safaricom == _Safaricom.mpesa && !hasMpesa) {
          return 'No M-Pesa number is linked yet. Type it below and it is saved with this withdrawal, or link it on the Accounts tab.';
        }
        if (_safaricom == _Safaricom.pochi && !hasPochi) {
          return 'No Pochi la Biashara number is linked yet. Type it below and it is saved with this withdrawal, or link it '
              'on the Accounts tab. The number must already have a Pochi la Biashara wallet.';
        }
        return null;
      case _Gateway.paypal:
        return (wallet.paypalEmail ?? '').isEmpty
            ? 'No PayPal email is linked yet. Type it below and it is saved with this withdrawal, or link it on the Accounts tab.'
            : null;
      case _Gateway.flutterwave:
        return !linked.loading && !linked.flutterwave.linked
            ? 'No Flutterwave mobile money number is linked yet. Type the details below, or link them on the Accounts tab so they fill in by themselves.'
            : null;
      case _Gateway.stripe:
      case _Gateway.nowpayments:
        return null;
    }
  }

  String get _hint {
    switch (_gateway) {
      case _Gateway.mpesa:
        return _safaricom == _Safaricom.mpesa
            ? 'Sent to your M-Pesa number, which receives Kenyan shillings.'
            : 'Sent to your Pochi la Biashara number, which receives Kenyan shillings.';
      case _Gateway.stripe:
        return 'Sent in US dollars to the bank account you linked with Stripe.';
      case _Gateway.paypal:
        return 'Sent to your PayPal email in US dollars.';
      case _Gateway.flutterwave:
        return 'Sent to your mobile money number in the currency you pick, so choose the currency of that number\'s country.';
      case _Gateway.nowpayments:
        return 'Sent as crypto to the wallet address you type. A crypto payment cannot be taken back, so check the address and the coin.';
    }
  }

  String? _validDestination(String? value) {
    final text = (value ?? '').trim();
    switch (_gateway) {
      case _Gateway.paypal:
        return text.contains('@') ? null : 'Enter the PayPal email to pay';
      case _Gateway.nowpayments:
        return text.length >= 14 ? null : 'Enter the full wallet address';
      case _Gateway.mpesa:
      case _Gateway.flutterwave:
        return text.length >= 9 ? null : 'Enter the phone number that receives the money';
      case _Gateway.stripe:
        return null;
    }
  }

  Map<String, dynamic>? _extra() {
    switch (_gateway) {
      case _Gateway.flutterwave:
        final name = _beneficiary.text.trim();
        return {
          'flutterwaveAccountBank': _network,
          'flutterwaveAccountNumber': internationalPhone(_destination.text),
          'flutterwaveTransferType': 'MOBILE_MONEY',
          if (name.isNotEmpty) 'flutterwaveBeneficiaryName': name,
        };
      case _Gateway.nowpayments:
        return {'destination': _destination.text.trim(), 'nowPaymentsCurrency': _coin};
      case _Gateway.mpesa:
      case _Gateway.stripe:
      case _Gateway.paypal:
        return null;
    }
  }

  Future<void> _submit(String currency) async {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(walletProvider.notifier);

    if (_gateway == _Gateway.stripe && !ref.read(linkedProvider).bank.ready) {
      Helpers.showToast('Link your bank account with Stripe first', isError: true);
      return;
    }

    if (_gateway == _Gateway.mpesa || _gateway == _Gateway.paypal) {
      final isPhone = _gateway == _Gateway.mpesa;
      final typed = isPhone ? internationalPhone(_destination.text) : _destination.text.trim();
      final saved = isPhone ? internationalPhone(_savedDestination() ?? '') : (_savedDestination() ?? '');
      // The wallet service only ever pays a destination saved on the wallet, so a new or changed one is saved first.
      if (typed != saved || _gateway == _Gateway.paypal) {
        if (_gateway == _Gateway.mpesa && _safaricom == _Safaricom.pochi) {
          await showPochiNotice(context);
          if (!mounted) return;
        }
        final error = switch (_gateway) {
          _Gateway.paypal => await notifier.savePayoutDestination('/wallet/paypal-email', 'paypalEmail', typed),
          _ when _safaricom == _Safaricom.pochi =>
            await notifier.savePayoutDestination('/wallet/pochi-phone', 'pochiPhoneNumber', typed),
          _ => await notifier.savePayoutDestination('/wallet/mpesa-phone', 'mpesaPhoneNumber', typed),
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
      provider: _providerName,
      amount: double.parse(_amount.text.trim()),
      currency: currency,
      remarks: _note.text.trim(),
      extra: _extra(),
    );
    if (!mounted) return;

    final waitingForCode = result.success && _gateway == _Gateway.nowpayments && result.reference != null;
    setState(() {
      if (waitingForCode) {
        _cryptoId = result.reference;
        _outcome = 'Your crypto payout is created. Enter the verification code from your NOWPayments two step login to '
            'start it. If it is not verified within one hour it is cancelled and nothing is taken from your wallet.';
      } else {
        _outcome = result.message.isEmpty
            ? (result.success ? 'Withdrawal requested' : 'Withdrawal failed')
            : result.message;
      }
      _outcomeOk = result.success;
    });
    Helpers.showToast(waitingForCode ? 'Payout created, enter the verification code' : _outcome!, isError: !result.success);
    if (result.success) {
      _amount.clear();
      _note.clear();
      _code.clear();
    }
  }

  Future<void> _verify() async {
    final id = _cryptoId;
    final code = _code.text.trim();
    if (id == null) return;
    if (code.isEmpty) {
      Helpers.showToast('Enter the verification code', isError: true);
      return;
    }
    final error = await ref.read(walletProvider.notifier).verifyCryptoPayout(id, code);
    if (!mounted) return;
    if (error != null) {
      Helpers.showToast(error, isError: true);
      setState(() {
        _outcome = error;
        _outcomeOk = false;
      });
      return;
    }
    setState(() {
      _cryptoId = null;
      _outcome = 'Verified. Your crypto payout is now being processed, and your wallet is charged once it is sent.';
      _outcomeOk = true;
    });
    _code.clear();
    Helpers.showToast('Crypto payout verified');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final busy = ref.watch(walletProvider.select((s) => s.busy));
    final rates = ref.watch(currencyRatesProvider).value ?? CurrencyRates.fallback;
    final linked = ref.watch(linkedProvider);
    final wallet = widget.wallet;
    final currency = _currency ?? wallet.preferredCurrency;
    final bankMissing = _gateway == _Gateway.stripe && !linked.bank.ready;

    // The mobile money number saved on the Accounts tab fills in by itself once it has been read.
    ref.listen<LinkedState>(linkedProvider, (previous, next) {
      if (_gateway != _Gateway.flutterwave || _destination.text.isNotEmpty || !next.flutterwave.linked) return;
      setState(() {
        _destination.text = phoneForBox(next.flutterwave.phone);
        final network = next.flutterwave.network;
        if (network != null && kFlutterwaveNetworks.contains(network)) _network = network;
      });
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Withdraw',
          subtitle: 'Choose where the money goes. Type the amount in any currency, and your wallet is charged the US '
              'dollar equivalent plus a small fee.',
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
        const FieldGroupLabel('Withdraw to'),
        GatewayPicker(
          options: [
            for (final gateway in _Gateway.values)
              GatewayOption(id: gateway.name, label: gateway.label, icon: gateway.icon),
          ],
          selected: _gateway.name,
          onChanged: (id) => _pick(_Gateway.values.byName(id)),
        ),
        if (_gateway == _Gateway.mpesa) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedPills(
              labels: const ['M-Pesa number', 'Pochi la Biashara'],
              selected: _safaricom.index,
              onChanged: (i) => _pickSafaricom(_Safaricom.values[i]),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Text(_hint, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
        const SizedBox(height: 20),
        const FieldGroupLabel('Details'),
        if (bankMissing) ...[
          InfoBanner(
            message: linked.bank.linked
                ? 'Stripe has not finished checking your bank account yet. Finish it on the Accounts tab to withdraw.'
                : 'Link a bank account with Stripe on the Accounts tab before you withdraw through Stripe.',
            icon: Icons.account_balance_outlined,
            tone: p.warning,
          ),
          if (widget.onOpenLinked != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onOpenLinked,
                icon: const Icon(Icons.link),
                label: const Text('Open linked accounts'),
              ),
            ),
          const SizedBox(height: 10),
        ],
        if (_notLinkedMessage(wallet, linked) != null) ...[
          InfoBanner(message: _notLinkedMessage(wallet, linked)!, icon: Icons.link_off, tone: p.warning),
          if (widget.onOpenLinked != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: compactButton(context),
                onPressed: widget.onOpenLinked,
                icon: const Icon(Icons.link, size: 16),
                label: const Text('Open Accounts'),
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (_gateway == _Gateway.stripe && linked.bank.ready) ...[
          InfoBanner(
            message: 'Paying out to ${linked.bank.description}.',
            icon: Icons.account_balance_outlined,
            tone: p.success,
          ),
          const SizedBox(height: 14),
        ],
        Form(
          key: _formKey,
          child: Column(
            children: [
              if (_gateway == _Gateway.flutterwave) ...[
                DropdownButtonFormField<String>(
                  initialValue: _network,
                  decoration: const InputDecoration(
                    labelText: 'Mobile network',
                    prefixIcon: Icon(Icons.cell_tower),
                  ),
                  items: [
                    for (final network in kFlutterwaveNetworks) DropdownMenuItem(value: network, child: Text(network)),
                  ],
                  onChanged: (value) => setState(() => _network = value ?? _network),
                ),
                const SizedBox(height: 14),
              ],
              if (_gateway == _Gateway.nowpayments) ...[
                DropdownButtonFormField<String>(
                  initialValue: _coin,
                  decoration: const InputDecoration(
                    labelText: 'Send as',
                    prefixIcon: Icon(Icons.currency_bitcoin),
                  ),
                  items: [
                    for (final coin in kCryptoCoins) DropdownMenuItem(value: coin, child: Text(coin.toUpperCase())),
                  ],
                  onChanged: (value) => setState(() => _coin = value ?? _coin),
                ),
                const SizedBox(height: 14),
              ],
              if (_gateway != _Gateway.stripe) ...[
                TextFormField(
                  controller: _destination,
                  keyboardType: _gateway == _Gateway.paypal
                      ? TextInputType.emailAddress
                      : (_isPhone ? TextInputType.phone : TextInputType.text),
                  decoration: InputDecoration(
                    labelText: _gateway == _Gateway.paypal
                        ? 'PayPal email'
                        : (_gateway == _Gateway.nowpayments ? 'Wallet address' : 'Phone number that receives the money'),
                    hintText: _gateway == _Gateway.paypal
                        ? 'you@example.com'
                        : (_gateway == _Gateway.nowpayments ? 'Paste the full address' : '7XXXXXXXX'),
                    prefixIcon: _isPhone
                        ? PhoneCountryButton(controller: _destination)
                        : Icon(_gateway == _Gateway.paypal ? Icons.alternate_email : Icons.account_balance_wallet_outlined),
                  ),
                  validator: _validDestination,
                ),
                if (_gateway == _Gateway.mpesa) SafaricomNameCheck(controller: _destination),
                const SizedBox(height: 14),
              ],
              if (_gateway == _Gateway.flutterwave) ...[
                TextFormField(
                  controller: _beneficiary,
                  decoration: const InputDecoration(
                    labelText: 'Name on the account (optional)',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              CurrencyAmountField(
                controller: _amount,
                currency: currency,
                rates: rates,
                label: 'Amount',
                target: _payoutCurrency(currency),
                lead: _gateway == _Gateway.nowpayments ? 'That is worth about' : 'The recipient gets about',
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
        FormSubmit(
          label: 'Withdraw with ${_gateway.label}',
          icon: Icons.north_east,
          busy: busy,
          onPressed: (busy || wallet.isFrozen || bankMissing) ? null : () => _submit(currency),
        ),
        if (_outcome != null) ...[
          const SizedBox(height: 16),
          InfoBanner(
            message: _outcome!,
            icon: _outcomeOk ? Icons.check_circle_outline : Icons.error_outline,
            tone: _outcomeOk ? p.success : p.danger,
          ),
        ],
        if (_cryptoId != null) ...[
          const SizedBox(height: 14),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Verification code',
              prefixIcon: Icon(Icons.password),
            ),
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: busy ? null : _verify,
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Verify and send'),
            ),
          ),
        ],
      ],
    );
  }
}
