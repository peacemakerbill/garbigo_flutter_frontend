import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/countries.dart';
import 'package:garbigo_frontend/core/geo/currencies.dart';
import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/geo/search_picker.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart';
import 'package:garbigo_frontend/features/wallet/models/linked_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/linked_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

enum _FlowKind { none, waiting, openLink, crypto, done, failed }

class _Flow {
  const _Flow({
    this.kind = _FlowKind.none,
    this.message = '',
    this.reference,
    this.url,
    this.record,
  });

  final _FlowKind kind;
  final String message;
  final String? reference;
  final String? url;
  final DepositRecord? record;
}

const List<String> _flutterwaveNetworks = ['MTN', 'VODAFONE', 'AIRTELTIGO', 'AIRTEL', 'TIGO'];
const List<String> _cryptoChoices = ['usdttrc20', 'usdtbsc', 'btc', 'eth', 'ltc'];

class DepositPanel extends ConsumerStatefulWidget {
  const DepositPanel({
    super.key,
    required this.defaultPhone,
    this.savedCard,
    this.paypalLinked = true,
    this.onOpenLinked,
  });

  final String? defaultPhone;

  /// Whether a PayPal account is linked to the wallet.
  final bool paypalLinked;

  /// A description of the card saved with Stripe, such as "Visa ending 4242", or null when none is saved.
  final String? savedCard;

  /// Opens the Accounts tab, where cards and other services are linked.
  final VoidCallback? onOpenLinked;

  @override
  ConsumerState<DepositPanel> createState() => _DepositPanelState();
}

class _DepositPanelState extends ConsumerState<DepositPanel> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _country = TextEditingController(text: '233');
  final _currency = TextEditingController(text: 'GHS');
  String _countryIso = 'GH';

  DepositProvider _provider = DepositProvider.mpesa;
  String _network = _flutterwaveNetworks.first;
  String _crypto = _cryptoChoices.first;
  String _priceCurrency = 'usd';
  _Flow _flow = const _Flow();

  @override
  void initState() {
    super.initState();
    final saved = widget.defaultPhone;
    if (saved != null) _phone.text = phoneForBox(saved);
  }

  @override
  void dispose() {
    _amount.dispose();
    _phone.dispose();
    _name.dispose();
    _country.dispose();
    _currency.dispose();
    super.dispose();
  }

  void _setFlow(_Flow flow) {
    if (mounted) setState(() => _flow = flow);
  }

  void _pickProvider(DepositProvider provider) {
    setState(() {
      _provider = provider;
      _flow = const _Flow();
    });
  }

  DepositDraft _buildDraft() {
    final amount = double.parse(_amount.text.trim());
    switch (_provider) {
      case DepositProvider.mpesa:
        return DepositDraft(
          provider: _provider,
          amount: amount,
          phoneNumber: internationalPhone(_phone.text),
        );
      case DepositProvider.stripe:
      case DepositProvider.paypal:
        return DepositDraft(provider: _provider, amount: amount);
      case DepositProvider.flutterwave:
        return DepositDraft(
          provider: _provider,
          amount: amount,
          currency: _currency.text.trim().toUpperCase(),
          customerName: _name.text.trim(),
          customerPhone: internationalPhone(_phone.text),
          countryCode: _country.text.trim(),
          mobileNetwork: _network,
        );
      case DepositProvider.nowpayments:
        return DepositDraft(
          provider: _provider,
          amount: amount,
          cryptoCurrency: _crypto,
          priceCurrency: _priceCurrency,
        );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(walletProvider.notifier);
    _setFlow(const _Flow(kind: _FlowKind.waiting, message: 'Contacting the payment provider'));

    final result = await notifier.deposit(_buildDraft());
    if (!mounted) return;

    if (!result.success) {
      _setFlow(_Flow(kind: _FlowKind.failed, message: result.message));
      Helpers.showToast(result.message, isError: true);
      return;
    }

    switch (_provider) {
      case DepositProvider.mpesa:
        await _watch(result.reference, result.message);
        break;
      case DepositProvider.stripe:
        await _handleStripe(result);
        break;
      case DepositProvider.paypal:
        await _handlePaypal(result);
        break;
      case DepositProvider.flutterwave:
        await _handleFlutterwave(result);
        break;
      case DepositProvider.nowpayments:
        await _handleCrypto(result);
        break;
    }
  }

  Future<void> _watch(String? reference, String message) async {
    _setFlow(_Flow(kind: _FlowKind.waiting, message: message, reference: reference));
    final record = await ref.read(walletProvider.notifier).watchDeposit(reference);
    if (!mounted) return;
    if (record == null) {
      _setFlow(const _Flow(
        kind: _FlowKind.none,
        message: 'Still waiting. It will appear in History once the provider confirms it.',
      ));
      return;
    }
    if (record.isSuccess) {
      _setFlow(_Flow(kind: _FlowKind.done, message: 'Deposit received', record: record));
      Helpers.showToast('Deposit received');
    } else {
      _setFlow(_Flow(
        kind: _FlowKind.failed,
        message: record.failureReason ?? 'The deposit did not go through.',
        record: record,
      ));
    }
  }

  Future<void> _handleStripe(PaymentResult result) async {
    final reference = result.reference ?? '';
    if (!reference.contains('_secret_')) {
      _setFlow(_Flow(kind: _FlowKind.done, message: result.message));
      Helpers.showToast('Deposit received');
      return;
    }
    final intentId = reference.split('_secret_').first;
    final url = ref.read(walletProvider.notifier).stripeCheckoutUrl(reference);
    _setFlow(_Flow(
      kind: _FlowKind.openLink,
      message: 'Open the secure card page, pay, then come back and confirm.',
      reference: intentId,
      url: url,
    ));
    await _open(url);
  }

  Future<void> _handlePaypal(PaymentResult result) async {
    final reference = result.reference ?? '';
    if (!reference.startsWith('http')) {
      _setFlow(_Flow(kind: _FlowKind.done, message: result.message));
      Helpers.showToast('Deposit received');
      return;
    }
    final orderId = Uri.tryParse(reference)?.queryParameters['token'];
    _setFlow(_Flow(
      kind: _FlowKind.openLink,
      message: 'Approve the payment in PayPal, then come back and confirm.',
      reference: orderId,
      url: reference,
    ));
    await _open(reference);
  }

  Future<void> _handleFlutterwave(PaymentResult result) async {
    final reference = result.reference ?? '';
    if (reference.startsWith('http')) {
      _setFlow(_Flow(
        kind: _FlowKind.openLink,
        message: 'Authorise the charge, then come back and confirm.',
        url: reference,
      ));
      await _open(reference);
      return;
    }
    await _watch(reference, result.message);
  }

  Future<void> _handleCrypto(PaymentResult result) async {
    final notifier = ref.read(walletProvider.notifier);
    await notifier.loadHistory();
    if (!mounted) return;
    DepositRecord? match;
    for (final record in ref.read(walletProvider).deposits) {
      if (record.providerReference == result.reference) {
        match = record;
        break;
      }
    }
    _setFlow(_Flow(
      kind: _FlowKind.crypto,
      message: result.message,
      reference: result.reference,
      record: match,
    ));
    final record = await notifier.watchDeposit(
      result.reference,
      timeout: const Duration(minutes: 10),
      interval: const Duration(seconds: 8),
    );
    if (!mounted || record == null) return;
    if (record.isSuccess) {
      _setFlow(_Flow(kind: _FlowKind.done, message: 'Crypto deposit received', record: record));
      Helpers.showToast('Deposit received');
    } else {
      _setFlow(_Flow(
        kind: _FlowKind.failed,
        message: record.failureReason ?? 'The crypto payment did not complete.',
        record: record,
      ));
    }
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      Helpers.showToast('Could not open the payment page', isError: true);
    }
  }

  Future<void> _confirm() async {
    final notifier = ref.read(walletProvider.notifier);
    PaymentResult result;
    switch (_provider) {
      case DepositProvider.stripe:
        final id = _flow.reference;
        if (id == null) return;
        result = await notifier.confirmStripe(id);
        break;
      case DepositProvider.paypal:
        final id = _flow.reference;
        if (id == null) {
          Helpers.showToast('Order reference missing. Start the deposit again.', isError: true);
          return;
        }
        result = await notifier.confirmPaypal(id);
        break;
      case DepositProvider.flutterwave:
        final pending = await notifier.latestPending(DepositProvider.flutterwave);
        final txRef = pending?.reference;
        if (txRef == null) {
          Helpers.showToast('No pending mobile money deposit found yet.', isError: true);
          return;
        }
        result = await notifier.confirmFlutterwave(txRef);
        break;
      default:
        return;
    }
    if (!mounted) return;
    if (result.success) {
      _setFlow(_Flow(kind: _FlowKind.done, message: result.message));
      Helpers.showToast('Deposit received');
    } else {
      Helpers.showToast(result.message, isError: true);
    }
  }

  String? _requiredAmount(String? value) {
    final amount = double.tryParse((value ?? '').trim());
    if (amount == null || amount <= 0) return 'Enter an amount above zero';
    return null;
  }

  String? _required(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  /// Why the chosen service has nothing linked yet, or null when it has. Nothing here stops a deposit, it only says what
  /// is missing and what the person will be asked for instead.
  String? _notLinkedMessage(LinkedState linked) {
    switch (_provider) {
      case DepositProvider.mpesa:
        return (widget.defaultPhone ?? '').isEmpty
            ? 'No M-Pesa number is linked yet. Type the number that gets the prompt below, or link it on the Accounts tab so it fills in by itself.'
            : null;
      case DepositProvider.stripe:
        return widget.savedCard == null
            ? 'No card is saved with Stripe yet. Save one on the Accounts tab to pay in a single tap.'
            : null;
      case DepositProvider.paypal:
        return widget.paypalLinked
            ? null
            : 'No PayPal account is linked yet. You can still pay by approving the payment on PayPal, or link it on the Accounts tab.';
      case DepositProvider.flutterwave:
        return !linked.loading && !linked.flutterwave.linked
            ? 'No Flutterwave mobile money number is linked yet. Type the details below, or link them on the Accounts tab.'
            : null;
      case DepositProvider.nowpayments:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final busy = ref.watch(walletProvider.select((s) => s.busy));
    final waiting = _flow.kind == _FlowKind.waiting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Add money',
          subtitle: 'Pick how you want to pay',
        ),
        const SizedBox(height: 18),
        const FieldGroupLabel('Pay with'),
        GatewayPicker(
          options: [
            for (final option in DepositProvider.values)
              GatewayOption(id: option.name, label: option.label, icon: _depositIcon(option)),
          ],
          selected: _provider.name,
          onChanged: (id) => _pickProvider(DepositProvider.values.byName(id)),
        ),
        const SizedBox(height: 10),
        Text(_provider.hint, style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
        if (_provider == DepositProvider.stripe && widget.savedCard != null && widget.onOpenLinked != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.credit_card, size: 18, color: p.textMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your ${widget.savedCard} is charged straight away.',
                  style: TextStyle(color: p.textMuted, fontSize: 13),
                ),
              ),
              TextButton(
                style: compactButton(context),
                onPressed: widget.onOpenLinked,
                child: const Text('Manage cards'),
              ),
            ],
          ),
        ],
        if (_notLinkedMessage(ref.watch(linkedProvider)) != null) ...[
          const SizedBox(height: 12),
          InfoBanner(message: _notLinkedMessage(ref.watch(linkedProvider))!, icon: Icons.link_off, tone: p.warning),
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
        ],
        const SizedBox(height: 20),
        const FieldGroupLabel('Details'),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  labelText: _provider == DepositProvider.flutterwave
                      ? 'Amount in ${_currency.text.toUpperCase()}'
                      : 'Amount in ${_provider.defaultCurrency}',
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
                validator: _requiredAmount,
              ),
              if (_provider == DepositProvider.mpesa ||
                  (_provider == DepositProvider.flutterwave && _currency.text.trim().length == 3))
                AmountEquivalent(
                  controller: _amount,
                  currency: _provider == DepositProvider.flutterwave
                      ? _currency.text.trim().toUpperCase()
                      : 'KES',
                  rates: ref.watch(currencyRatesProvider).value ?? CurrencyRates.fallback,
                  lead: 'Your wallet will be credited about',
                ),
              ..._extraFields(),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FormSubmit(
          label: 'Deposit with ${_provider.label}',
          icon: Icons.arrow_upward,
          busy: busy,
          onPressed: (busy || waiting) ? null : _submit,
        ),
        const SizedBox(height: 16),
        _buildFlow(context),
      ],
    );
  }

  List<Widget> _extraFields() {
    switch (_provider) {
      case DepositProvider.mpesa:
        return [
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'M-Pesa phone number',
              hintText: '7XXXXXXXX',
              prefixIcon: PhoneCountryButton(controller: _phone),
            ),
            validator: (v) => _required(v, 'Enter the phone that will get the prompt'),
          ),
          PhoneOwnerCheck(controller: _phone, ownerIs: OwnerIs.you),
        ];
      case DepositProvider.stripe:
      case DepositProvider.paypal:
        return const [];
      case DepositProvider.flutterwave:
        return [
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PickerField<String>(
                  label: 'Currency',
                  title: 'Choose a currency',
                  value: _currency.text.trim().toUpperCase(),
                  items: currencyItems(worldCurrencyNames.keys),
                  onChanged: (code) => setState(() => _currency.text = code),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PickerField<String>(
                  label: 'Country',
                  title: 'Choose the country of the account',
                  value: _countryIso,
                  items: countryItems(withDial: true),
                  onChanged: (iso) => setState(() {
                    _countryIso = iso;
                    _country.text = countryByIso(iso)?.dial ?? _country.text;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _network,
            decoration: const InputDecoration(
              labelText: 'Mobile network',
              prefixIcon: Icon(Icons.cell_tower),
            ),
            items: [
              for (final network in _flutterwaveNetworks)
                DropdownMenuItem(value: network, child: Text(network)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _network = value);
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Name on the mobile money account',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) => _required(v, 'Enter the account name'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Mobile money phone number',
              prefixIcon: PhoneCountryButton(controller: _phone),
            ),
            validator: (v) => _required(v, 'Enter the phone number'),
          ),
        ];
      case DepositProvider.nowpayments:
        return [
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _crypto,
            decoration: const InputDecoration(
              labelText: 'Pay with',
              prefixIcon: Icon(Icons.currency_bitcoin),
            ),
            items: [
              for (final coin in _cryptoChoices)
                DropdownMenuItem(value: coin, child: Text(coin.toUpperCase())),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _crypto = value);
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _priceCurrency,
            decoration: const InputDecoration(
              labelText: 'Amount is priced in',
              prefixIcon: Icon(Icons.price_change_outlined),
            ),
            items: const [
              DropdownMenuItem(value: 'usd', child: Text('USD')),
              DropdownMenuItem(value: 'kes', child: Text('KES')),
              DropdownMenuItem(value: 'eur', child: Text('EUR')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _priceCurrency = value);
            },
          ),
        ];
    }
  }

  Widget _buildFlow(BuildContext context) {
    final p = context.palette;
    switch (_flow.kind) {
      case _FlowKind.none:
        if (_flow.message.isEmpty) return const SizedBox.shrink();
        return InfoBanner(message: _flow.message);
      case _FlowKind.waiting:
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tint(p.primary, 0.10),
            borderRadius: BorderRadius.circular(p.radius * 0.7),
            border: Border.all(color: tint(p.primary, 0.4)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: p.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  _flow.message.isEmpty ? 'Waiting for confirmation' : _flow.message,
                  style: TextStyle(color: p.textStrong, height: 1.4),
                ),
              ),
            ],
          ),
        );
      case _FlowKind.openLink:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoBanner(message: _flow.message, icon: Icons.open_in_new),
            const SizedBox(height: 12),
            Row(
              children: [
                if (_flow.url != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _open(_flow.url!),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open page again'),
                    ),
                  ),
                if (_flow.url != null) const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _confirm,
                    icon: const Icon(Icons.check),
                    label: const Text('I have paid'),
                  ),
                ),
              ],
            ),
          ],
        );
      case _FlowKind.crypto:
        return _CryptoInstructions(flow: _flow);
      case _FlowKind.done:
        return InfoBanner(
          message: _flow.message,
          icon: Icons.check_circle_outline,
          tone: p.success,
        );
      case _FlowKind.failed:
        return InfoBanner(
          message: _flow.message,
          icon: Icons.error_outline,
          tone: p.danger,
        );
    }
  }
}

IconData _depositIcon(DepositProvider provider) {
  switch (provider) {
    case DepositProvider.mpesa:
      return Icons.phone_android;
    case DepositProvider.stripe:
      return Icons.credit_card;
    case DepositProvider.paypal:
      return Icons.paypal;
    case DepositProvider.flutterwave:
      return Icons.cell_tower;
    case DepositProvider.nowpayments:
      return Icons.currency_bitcoin;
  }
}

class _CryptoInstructions extends StatelessWidget {
  const _CryptoInstructions({required this.flow});

  final _Flow flow;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final record = flow.record;
    final address = record?.payAddress;
    final amount = record?.payAmount;
    final coin = record?.payCurrency?.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint(p.tertiary, 0.10),
        borderRadius: BorderRadius.circular(p.radius * 0.7),
        border: Border.all(color: tint(p.tertiary, 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Send the exact amount to this address',
            style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (amount != null && coin != null)
            _CopyLine(label: 'Amount', value: '$amount $coin', copyValue: amount),
          if (address != null) _CopyLine(label: 'Address', value: address, copyValue: address),
          if (address == null)
            Text(flow.message, style: TextStyle(color: p.textStrong, height: 1.4)),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: p.tertiary),
              ),
              const SizedBox(width: 10),
              Text(
                'Waiting for the network to confirm',
                style: TextStyle(color: p.textMuted, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CopyLine extends StatelessWidget {
  const _CopyLine({
    required this.label,
    required this.value,
    required this.copyValue,
  });

  final String label;
  final String value;
  final String copyValue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(label, style: TextStyle(color: p.textMuted, fontSize: 13)),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: Icon(Icons.copy, size: 18, color: p.primary),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: copyValue));
              Helpers.showToast('$label copied');
            },
          ),
        ],
      ),
    );
  }
}
