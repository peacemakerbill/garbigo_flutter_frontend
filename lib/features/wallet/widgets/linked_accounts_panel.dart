import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/countries.dart';
import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/wallet/models/linked_models.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/linked_provider.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

/// The payment services a person can link, one sub tab each.
enum _Gateway {
  mpesa('M-Pesa & Pochi', Icons.phone_android),
  stripe('Stripe', Icons.credit_card),
  paypal('PayPal', Icons.paypal),
  flutterwave('Flutterwave', Icons.cell_tower),
  nowpayments('NOWPayments', Icons.currency_bitcoin);

  const _Gateway(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// The Accounts tab: a sub tab for each payment service, where the person links, checks or removes their account with it.
/// Deposits and withdrawals use what is saved here.
class LinkedAccountsPanel extends ConsumerStatefulWidget {
  const LinkedAccountsPanel({super.key, required this.wallet});

  final WalletInfo wallet;

  @override
  ConsumerState<LinkedAccountsPanel> createState() => _LinkedAccountsPanelState();
}

class _LinkedAccountsPanelState extends ConsumerState<LinkedAccountsPanel> {
  final _mpesa = TextEditingController();
  final _pochi = TextEditingController();
  final _paypalEmail = TextEditingController();
  final _fwPhone = TextEditingController();
  String _fwNetwork = kFlutterwaveNetworks.first;
  bool _fwFilled = false;
  _Gateway _gateway = _Gateway.mpesa;

  /// Set once a page was opened in the browser, so the card can ask the person to confirm when they come back.
  String? _paypalToken;
  bool _bankOpened = false;

  /// The Stripe card page that is open right now. While it is set the app asks the wallet service every few seconds
  /// whether the card is saved, so the person never has to press anything when they come back.
  String? _cardSession;
  Timer? _cardTimer;
  bool _checkingCard = false;
  int _cardPolls = 0;

  @override
  void initState() {
    super.initState();
    _mpesa.text = phoneForBox(widget.wallet.mpesaPhone);
    _pochi.text = phoneForBox(widget.wallet.pochiPhone);
    _paypalEmail.text = widget.wallet.paypalEmail ?? '';
  }

  @override
  void dispose() {
    _cardTimer?.cancel();
    _mpesa.dispose();
    _pochi.dispose();
    _paypalEmail.dispose();
    _fwPhone.dispose();
    super.dispose();
  }

  void _say(String message, {bool error = false}) {
    if (mounted) Helpers.showToast(message, isError: error);
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) _say('Could not open the page', error: true);
  }

  Future<void> _reloadWallet() => ref.read(walletProvider.notifier).refreshBalance();

  Future<void> _saveNumber(String path, String field, TextEditingController controller, String name) async {
    final text = controller.text.trim();
    if (text.length < 9) {
      _say('Enter the full $name number', error: true);
      return;
    }
    // A Pochi number only works if it already has a Pochi la Biashara wallet, so say so before saving it.
    if (name == 'Pochi') {
      await showPochiNotice(context);
      if (!mounted) return;
    }
    final error = await ref.read(walletProvider.notifier).savePayoutDestination(path, field, internationalPhone(text));
    error == null ? _say('$name number saved') : _say(error, error: true);
  }

  Future<void> _removeNumber(String path, TextEditingController controller, String name) async {
    final sure = await confirmRemoval(
      context,
      title: 'Unlink your $name number?',
      message: name == 'Pochi'
          ? 'Pochi withdrawals stop until you link a Pochi la Biashara number again. Your M-Pesa number is not touched.'
          : 'M-Pesa deposits keep working, but M-Pesa withdrawals stop until you link a number again. Your Pochi number is not touched.',
    );
    if (!sure || !mounted) return;
    final error = await ref.read(walletProvider.notifier).removePayoutDestination(path);
    if (error != null) {
      _say(error, error: true);
      return;
    }
    controller.clear();
    _say('$name number unlinked');
  }

  Future<void> _savePaypalEmail() async {
    final text = _paypalEmail.text.trim();
    if (!text.contains('@')) {
      _say('Enter the PayPal email to pay', error: true);
      return;
    }
    final error = await ref.read(walletProvider.notifier).savePayoutDestination('/wallet/paypal-email', 'paypalEmail', text);
    error == null ? _say('PayPal payout email saved') : _say(error, error: true);
  }

  Future<void> _linkPaypal() async {
    final start = await ref.read(linkedProvider.notifier).startPaypal();
    if (!start.ok) {
      _say(start.error ?? 'PayPal could not be started', error: true);
      return;
    }
    setState(() => _paypalToken = start.reference);
    await _open(start.url!);
  }

  Future<void> _confirmPaypal() async {
    final token = _paypalToken;
    if (token == null) return;
    final error = await ref.read(linkedProvider.notifier).confirmPaypal(token);
    if (error != null) {
      _say(error, error: true);
      return;
    }
    setState(() => _paypalToken = null);
    await _reloadWallet();
    _say('PayPal account linked');
  }

  Future<void> _disconnectPaypal() async {
    final error = await ref.read(linkedProvider.notifier).disconnectPaypal();
    if (error != null) {
      _say(error, error: true);
      return;
    }
    await _reloadWallet();
    _say('PayPal account unlinked');
  }

  // Cards on Stripe's own page

  Future<void> _addCard() async {
    final start = await ref.read(linkedProvider.notifier).startCard();
    if (!start.ok) {
      _say(start.error ?? 'The card page could not be started', error: true);
      return;
    }
    if (!mounted) return;
    _watchCard(start.reference!);
    await _open(start.url!);
  }

  void _watchCard(String sessionId) {
    _cardTimer?.cancel();
    _cardPolls = 0;
    setState(() => _cardSession = sessionId);
    _cardTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _cardPolls++;
      // Stripe's page expires after 24 hours, but nobody waits that long. Stop asking after ten minutes.
      if (_cardPolls > 200) {
        _stopWatching();
        return;
      }
      _checkCard(quiet: true);
    });
  }

  void _stopWatching() {
    _cardTimer?.cancel();
    _cardTimer = null;
    if (mounted) setState(() => _cardSession = null);
  }

  Future<void> _checkCard({bool quiet = false}) async {
    final id = _cardSession;
    if (id == null || _checkingCard) return;
    _checkingCard = true;
    final result = await ref.read(linkedProvider.notifier).checkCard(id);
    _checkingCard = false;
    if (!mounted || _cardSession != id) return;
    if (result.saved) {
      _stopWatching();
      await _reloadWallet();
      _say('Card saved');
    } else if (result.expired) {
      _stopWatching();
      _say('The card page expired. Add the card again.', error: true);
    } else if (result.error != null && !quiet) {
      _say(result.error!, error: true);
    } else if (!quiet) {
      _say('Stripe has not received the card yet. Finish on its page first.');
    }
  }

  Future<void> _saveTestCard(TestCardOption card) async {
    final error = await ref.read(linkedProvider.notifier).saveTestCard(card.key);
    if (error != null) {
      _say(error, error: true);
      return;
    }
    await _reloadWallet();
    _say('${card.label} saved');
  }

  Future<void> _cardAction(Future<String?> Function() action, String done) async {
    final error = await action();
    if (error != null) {
      _say(error, error: true);
      return;
    }
    await _reloadWallet();
    _say(done);
  }

  // Stripe bank

  Future<void> _linkBank() async {
    final start = await ref.read(linkedProvider.notifier).startBank();
    if (!start.ok) {
      _say(start.error ?? 'Stripe could not be started', error: true);
      return;
    }
    setState(() => _bankOpened = true);
    await _open(start.url!);
  }

  Future<void> _refreshBank() async {
    final error = await ref.read(linkedProvider.notifier).refreshBank();
    if (error != null) {
      _say(error, error: true);
      return;
    }
    final bank = ref.read(linkedProvider).bank;
    if (bank.ready) {
      setState(() => _bankOpened = false);
      _say('Your bank account is ready for payouts');
    } else {
      _say('Stripe is still checking your details. Finish every step on its page, then try again.');
    }
  }

  Future<void> _unlinkBank() async {
    final error = await ref.read(linkedProvider.notifier).unlinkBank();
    error == null ? _say('Bank account unlinked') : _say(error, error: true);
  }

  // Flutterwave

  Future<void> _saveFlutterwave() async {
    final phone = _fwPhone.text.trim();
    if (phone.length < 9) {
      _say('Enter the full mobile money number', error: true);
      return;
    }
    final error = await ref.read(linkedProvider.notifier).saveFlutterwave(
          network: _fwNetwork,
          phone: internationalPhone(phone),
          reference: widget.wallet.accountNumber,
        );
    error == null ? _say('Flutterwave mobile money saved') : _say(error, error: true);
  }

  Future<void> _unlinkFlutterwave() async {
    final error = await ref.read(linkedProvider.notifier).unlinkFlutterwave();
    if (error != null) {
      _say(error, error: true);
      return;
    }
    setState(() {
      _fwPhone.clear();
      _fwFilled = false;
    });
    _say('Flutterwave mobile money removed');
  }

  bool _isLinked(_Gateway gateway, WalletInfo wallet, LinkedState linked) {
    switch (gateway) {
      case _Gateway.mpesa:
        return (wallet.mpesaPhone ?? '').isNotEmpty || (wallet.pochiPhone ?? '').isNotEmpty;
      case _Gateway.stripe:
        return linked.cards.isNotEmpty || linked.bank.linked;
      case _Gateway.paypal:
        return linked.paypal.linked || (wallet.paypalEmail ?? '').isNotEmpty;
      case _Gateway.flutterwave:
        return linked.flutterwave.linked;
      case _Gateway.nowpayments:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final linked = ref.watch(linkedProvider);
    final wallet = ref.watch(walletProvider.select((s) => s.wallet)) ?? widget.wallet;

    ref.listen<LinkedState>(linkedProvider, (previous, next) {
      if (_fwFilled || !next.flutterwave.linked) return;
      _fwFilled = true;
      _fwPhone.text = phoneForBox(next.flutterwave.phone);
      final network = next.flutterwave.network;
      if (network != null && kFlutterwaveNetworks.contains(network)) setState(() => _fwNetwork = network);
    });

    final isLinked = _isLinked(_gateway, wallet, linked);
    final neutral = _gateway == _Gateway.nowpayments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Linked accounts',
          subtitle: 'Link each payment service once. Deposits and withdrawals then use what you saved here.',
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final gateway in _Gateway.values) ...[
                _GatewayTab(
                  gateway: gateway,
                  selected: gateway == _gateway,
                  linked: _isLinked(gateway, wallet, linked),
                  onTap: () => setState(() => _gateway = gateway),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        if (linked.loading) ...[
          const SizedBox(height: 10),
          const LinearProgressIndicator(minHeight: 2),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: tint(p.surface, 0.7),
            borderRadius: BorderRadius.circular(p.radius),
            border: Border.all(color: p.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _gateway.label,
                      style: TextStyle(color: p.textStrong, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  _StatusPill(
                    text: neutral ? 'Nothing to link' : (isLinked ? 'Linked' : 'Not linked'),
                    tone: !neutral && isLinked ? p.success : p.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(_blurb(_gateway), style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4)),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _body(p, wallet, linked),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _blurb(_Gateway gateway) {
    switch (gateway) {
      case _Gateway.mpesa:
        return 'Safaricom. Money is paid out in Kenyan shillings to the numbers below.';
      case _Gateway.stripe:
        return 'Cards for adding money, and a bank account for taking money out.';
      case _Gateway.paypal:
        return 'Link your PayPal account to add money in one tap, and give an email to be paid to.';
      case _Gateway.flutterwave:
        return 'Mobile money across Africa, such as MTN, Airtel, Vodafone and Tigo.';
      case _Gateway.nowpayments:
        return 'Crypto with USDT, Bitcoin, Ethereum and Litecoin.';
    }
  }

  Widget _body(GarbigoPalette p, WalletInfo wallet, LinkedState linked) {
    switch (_gateway) {
      case _Gateway.mpesa:
        return _mpesaBody(wallet);
      case _Gateway.stripe:
        return _stripeBody(p, linked);
      case _Gateway.paypal:
        return _paypalBody(p, wallet, linked);
      case _Gateway.flutterwave:
        return _flutterwaveBody(p, linked);
      case _Gateway.nowpayments:
        return const InfoBanner(
          message: 'Deposits show a fresh address for each payment. For withdrawals you type the wallet address each '
              'time, so a wrong address can never be saved by mistake.',
        );
    }
  }

  // M-Pesa and Pochi

  Widget _mpesaBody(WalletInfo wallet) {
    final hasMpesa = (wallet.mpesaPhone ?? '').isNotEmpty;
    final hasPochi = (wallet.pochiPhone ?? '').isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SubHeading(text: 'M-Pesa'),
        TextFormField(
          controller: _mpesa,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: 'M-Pesa number',
            hintText: '7XXXXXXXX',
            helperText: 'Used for M-Pesa deposits and withdrawals.',
            prefixIcon: PhoneCountryButton(controller: _mpesa),
          ),
        ),
        SafaricomNameCheck(controller: _mpesa, ownerIs: OwnerIs.you),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              style: compactButton(context),
              onPressed: () => _saveNumber('/wallet/mpesa-phone', 'mpesaPhoneNumber', _mpesa, 'M-Pesa'),
              icon: const Icon(Icons.check, size: 16),
              label: Text(hasMpesa ? 'Update M-Pesa number' : 'Save M-Pesa number'),
            ),
            if (hasMpesa)
              OutlinedButton.icon(
                style: compactButton(context),
                onPressed: () => _removeNumber('/wallet/mpesa-phone', _mpesa, 'M-Pesa'),
                icon: Icon(Icons.link_off, size: 16, color: context.palette.danger),
                label: Text('Unlink', style: TextStyle(color: context.palette.danger)),
              ),
          ],
        ),
        const SizedBox(height: 22),
        const _SubHeading(text: 'Pochi la Biashara'),
        TextFormField(
          controller: _pochi,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: 'Pochi la Biashara number',
            hintText: '7XXXXXXXX',
            helperText: 'Must already have a Pochi la Biashara wallet. Pochi payouts go only to this number.',
            helperMaxLines: 2,
            prefixIcon: PhoneCountryButton(controller: _pochi),
          ),
        ),
        // A Pochi wallet is often registered to a business name, so the name found is shown without being judged
        // against the account holder's own name.
        SafaricomNameCheck(controller: _pochi),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              style: compactButton(context),
              onPressed: () => _saveNumber('/wallet/pochi-phone', 'pochiPhoneNumber', _pochi, 'Pochi'),
              icon: const Icon(Icons.check, size: 16),
              label: Text(hasPochi ? 'Update Pochi number' : 'Save Pochi number'),
            ),
            if (hasPochi)
              OutlinedButton.icon(
                style: compactButton(context),
                onPressed: () => _removeNumber('/wallet/pochi-phone', _pochi, 'Pochi'),
                icon: Icon(Icons.link_off, size: 16, color: context.palette.danger),
                label: Text('Unlink', style: TextStyle(color: context.palette.danger)),
              ),
          ],
        ),
      ],
    );
  }

  // Stripe

  Widget _stripeBody(GarbigoPalette p, LinkedState linked) {
    final bank = linked.bank;
    final mode = linked.cardMode;
    final cardBusy = linked.busy == 'card';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SubHeading(text: 'Cards'),
        if (linked.cards.isEmpty)
          Text('No card saved yet. A saved card is charged straight away when you deposit with Stripe.',
              style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4)),
        for (final card in linked.cards)
          _Row(
            icon: Icons.credit_card,
            title: card.title,
            tag: card.isDefault ? 'Default' : null,
            actions: [
              if (!card.isDefault)
                TextButton(
                  style: compactButton(context),
                  onPressed: linked.busy == 'card-${card.id}'
                      ? null
                      : () => _cardAction(() => ref.read(linkedProvider.notifier).makeDefaultCard(card.id), 'Default card changed'),
                  child: const Text('Make default'),
                ),
              TextButton(
                style: compactButton(context),
                onPressed: linked.busy == 'card-${card.id}'
                    ? null
                    : () => _cardAction(() => ref.read(linkedProvider.notifier).removeCard(card.id), 'Card removed'),
                child: Text('Remove', style: TextStyle(color: p.danger)),
              ),
            ],
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ElevatedButton.icon(
              style: compactButton(context),
              onPressed: cardBusy ? null : _addCard,
              icon: cardBusy ? const _Spinner() : const Icon(Icons.add_card, size: 16),
              label: Text(_cardSession == null ? 'Add a card' : 'Open the card page again'),
            ),
            if (_cardSession != null)
              OutlinedButton(
                style: compactButton(context),
                onPressed: () => _checkCard(),
                child: const Text('Check now'),
              ),
          ],
        ),
        if (_cardSession != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const _Spinner(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Waiting for you to finish on Stripe\'s page. This updates by itself, so you can just come back here.',
                  style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ),
        ],
        if (mode.simulationAvailable) ...[
          const SizedBox(height: 16),
          _TestCards(
            cards: mode.testCards,
            environment: mode.environment,
            busy: linked.busy,
            onPick: _saveTestCard,
          ),
        ],
        const SizedBox(height: 22),
        const _SubHeading(text: 'Bank account for withdrawals'),
        if (!bank.linked)
          Text('Stripe pays withdrawals into your own bank account. You confirm your details with Stripe once.',
              style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4))
        else
          _Row(
            icon: Icons.account_balance_outlined,
            title: bank.description,
            tag: bank.ready ? 'Ready' : 'Verification pending',
            tagTone: bank.ready ? p.success : p.warning,
            actions: const [],
          ),
        if (mode.simulationAvailable && !bank.ready) ...[
          const SizedBox(height: 6),
          Text('This is a test deployment, so Stripe\'s setup page accepts test details.',
              style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!bank.ready)
              OutlinedButton.icon(
                style: compactButton(context),
                onPressed: linked.busy == 'bank' ? null : _linkBank,
                icon: linked.busy == 'bank' ? const _Spinner() : const Icon(Icons.account_balance_outlined, size: 16),
                label: Text(bank.linked ? 'Continue setup with Stripe' : 'Link a bank account'),
              ),
            if (bank.linked && !bank.ready || _bankOpened)
              ElevatedButton.icon(
                style: compactButton(context),
                onPressed: linked.busy == 'bank' ? null : _refreshBank,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('I have finished, check now'),
              ),
            if (bank.linked)
              TextButton(
                style: compactButton(context),
                onPressed: linked.busy == 'bank' ? null : _unlinkBank,
                child: Text('Unlink', style: TextStyle(color: p.danger)),
              ),
          ],
        ),
      ],
    );
  }

  // PayPal

  Widget _paypalBody(GarbigoPalette p, WalletInfo wallet, LinkedState linked) {
    final paypal = linked.paypal;
    final hasEmail = (wallet.paypalEmail ?? '').isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SubHeading(text: 'Account for deposits'),
        if (paypal.linked)
          _Row(icon: Icons.verified_user_outlined, title: paypal.email ?? 'PayPal account', tag: 'Linked', actions: [
            TextButton(
              style: compactButton(context),
              onPressed: linked.busy == 'paypal' ? null : _disconnectPaypal,
              child: Text('Unlink', style: TextStyle(color: p.danger)),
            ),
          ])
        else
          Text('Not linked yet. You approve the link on PayPal, then come back and confirm.',
              style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4)),
        if (!paypal.linked) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                style: compactButton(context),
                onPressed: linked.busy == 'paypal' ? null : _linkPaypal,
                icon: linked.busy == 'paypal' ? const _Spinner() : const Icon(Icons.link, size: 16),
                label: Text(_paypalToken == null ? 'Link PayPal' : 'Open PayPal again'),
              ),
              if (_paypalToken != null)
                OutlinedButton.icon(
                  style: compactButton(context),
                  onPressed: linked.busy == 'paypal' ? null : _confirmPaypal,
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('I have approved it'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        const _SubHeading(text: 'Email for withdrawals'),
        TextFormField(
          controller: _paypalEmail,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'PayPal email',
            hintText: 'you@example.com',
            prefixIcon: Icon(Icons.alternate_email),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: compactButton(context),
            onPressed: _savePaypalEmail,
            icon: const Icon(Icons.check, size: 16),
            label: Text(hasEmail ? 'Update email' : 'Save email'),
          ),
        ),
      ],
    );
  }

  // Flutterwave

  Widget _flutterwaveBody(GarbigoPalette p, LinkedState linked) {
    final fw = linked.flutterwave;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _fwNetwork,
          decoration: const InputDecoration(labelText: 'Mobile network', prefixIcon: Icon(Icons.cell_tower)),
          items: [
            for (final network in kFlutterwaveNetworks) DropdownMenuItem(value: network, child: Text(network)),
          ],
          onChanged: (value) => setState(() => _fwNetwork = value ?? _fwNetwork),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _fwPhone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: 'Mobile money number',
            hintText: 'Pick the country, then type the number',
            prefixIcon: PhoneCountryButton(controller: _fwPhone),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: compactButton(context),
              onPressed: linked.busy == 'flutterwave' ? null : _saveFlutterwave,
              icon: linked.busy == 'flutterwave' ? const _Spinner() : const Icon(Icons.check, size: 16),
              label: Text(fw.linked ? 'Update number' : 'Save number'),
            ),
            if (fw.linked)
              TextButton(
                style: compactButton(context),
                onPressed: linked.busy == 'flutterwave' ? null : _unlinkFlutterwave,
                child: Text('Remove', style: TextStyle(color: p.danger)),
              ),
          ],
        ),
      ],
    );
  }
}

/// One pill in the row that picks the payment service. A small dot says it is already linked.
class _GatewayTab extends StatelessWidget {
  const _GatewayTab({required this.gateway, required this.selected, required this.linked, required this.onTap});

  final _Gateway gateway;
  final bool selected;
  final bool linked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected ? p.primary : p.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? tint(p.primary, 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? tint(p.primary, 0.55) : p.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(gateway.icon, size: 16, color: color),
            const SizedBox(width: 7),
            Text(
              gateway.label,
              style: TextStyle(color: selected ? p.textStrong : p.textMuted, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            if (linked) ...[
              const SizedBox(width: 7),
              Container(width: 7, height: 7, decoration: BoxDecoration(color: p.success, shape: BoxShape.circle)),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.tone});

  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: tint(tone, 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tint(tone, 0.45)),
      ),
      child: Text(text, style: TextStyle(color: tone, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

/// Stripe's test cards, one tap each. Only built when the wallet service says this deployment allows them, so in
/// production the whole box is simply not there.
class _TestCards extends StatelessWidget {
  const _TestCards({required this.cards, required this.environment, required this.busy, required this.onPick});

  final List<TestCardOption> cards;
  final String environment;
  final String? busy;
  final void Function(TestCardOption card) onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint(p.warning, 0.08),
        borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(2.0, 12.0).toDouble()),
        border: Border.all(color: tint(p.warning, 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.science_outlined, size: 16, color: p.warning),
              const SizedBox(width: 6),
              Text(
                environment.isEmpty ? 'Test cards' : 'Test cards ($environment)',
                style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Save one of Stripe\'s test cards in one tap. This box only exists while the service runs in a sandbox.',
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final card in cards)
                Tooltip(
                  message: card.note,
                  child: ActionChip(
                    avatar: busy == 'card-test-${card.key}'
                        ? const _Spinner()
                        : Icon(Icons.credit_card, size: 16, color: p.textMuted),
                    label: Text(card.label, style: const TextStyle(fontSize: 12.5)),
                    onPressed: busy == null ? () => onPick(card) : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubHeading extends StatelessWidget {
  const _SubHeading({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: TextStyle(color: p.textStrong, fontSize: 13.5, fontWeight: FontWeight.w700)),
    );
  }
}

/// A saved item such as a card or a bank account, with its actions on the right.
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.actions, this.tag, this.tagTone});

  final IconData icon;
  final String title;
  final String? tag;
  final Color? tagTone;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = tagTone ?? p.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(2.0, 12.0).toDouble()),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 2,
        children: [
          Icon(icon, size: 18, color: p.textMuted),
          Text(title, style: TextStyle(color: p.textStrong, fontSize: 13.5, fontWeight: FontWeight.w600)),
          if (tag != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: tint(tone, 0.14), borderRadius: BorderRadius.circular(4)),
              child: Text(tag!, style: TextStyle(color: tone, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ...actions,
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2));
}
