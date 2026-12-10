import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/wallet/models/linked_models.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/linked_provider.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

/// The Accounts tab: one card for each payment service, where the person links, checks or removes their account with it.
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

  /// Set once a page was opened in the browser, so the card can ask the person to confirm when they come back.
  String? _paypalToken;
  String? _cardIntent;
  bool _bankOpened = false;

  @override
  void initState() {
    super.initState();
    _mpesa.text = widget.wallet.mpesaPhone ?? '';
    _pochi.text = widget.wallet.pochiPhone ?? '';
    _paypalEmail.text = widget.wallet.paypalEmail ?? '';
  }

  @override
  void dispose() {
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
    final error = await ref.read(walletProvider.notifier).savePayoutDestination(path, field, text);
    error == null ? _say('$name number saved') : _say(error, error: true);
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

  Future<void> _addCard() async {
    final start = await ref.read(linkedProvider.notifier).startCard();
    if (!start.ok) {
      _say(start.error ?? 'The card page could not be started', error: true);
      return;
    }
    setState(() => _cardIntent = start.reference);
    await _open(start.url!);
  }

  Future<void> _confirmCard() async {
    final id = _cardIntent;
    if (id == null) return;
    final error = await ref.read(linkedProvider.notifier).confirmCard(id);
    if (error != null) {
      _say(error, error: true);
      return;
    }
    setState(() => _cardIntent = null);
    await _reloadWallet();
    _say('Card saved');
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

  Future<void> _saveFlutterwave() async {
    final phone = _fwPhone.text.trim();
    if (phone.length < 9) {
      _say('Enter the full mobile money number', error: true);
      return;
    }
    final error = await ref.read(linkedProvider.notifier).saveFlutterwave(
          network: _fwNetwork,
          phone: phone,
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final linked = ref.watch(linkedProvider);
    final wallet = ref.watch(walletProvider.select((s) => s.wallet)) ?? widget.wallet;

    ref.listen<LinkedState>(linkedProvider, (previous, next) {
      if (_fwFilled || !next.flutterwave.linked) return;
      _fwFilled = true;
      _fwPhone.text = next.flutterwave.phone ?? '';
      final network = next.flutterwave.network;
      if (network != null && kFlutterwaveNetworks.contains(network)) setState(() => _fwNetwork = network);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Linked accounts',
          subtitle: 'Link each payment service once. Deposits and withdrawals then use what you saved here.',
        ),
        const SizedBox(height: 18),
        if (linked.loading) const LinearProgressIndicator(minHeight: 3),
        _mpesaCard(p, wallet, linked),
        const SizedBox(height: 14),
        _stripeCard(p, linked),
        const SizedBox(height: 14),
        _paypalCard(p, wallet, linked),
        const SizedBox(height: 14),
        _flutterwaveCard(p, linked),
        const SizedBox(height: 14),
        _nowPaymentsCard(),
      ],
    );
  }

  // M-Pesa and Pochi

  Widget _mpesaCard(GarbigoPalette p, WalletInfo wallet, LinkedState linked) {
    final hasMpesa = (wallet.mpesaPhone ?? '').isNotEmpty;
    final hasPochi = (wallet.pochiPhone ?? '').isNotEmpty;
    return _GatewayCard(
      icon: Icons.phone_android,
      name: 'M-Pesa & Pochi',
      blurb: 'Safaricom. Money is paid out in Kenyan shillings to the numbers below.',
      status: hasMpesa || hasPochi ? 'Linked' : 'Not linked',
      linked: hasMpesa || hasPochi,
      children: [
        TextFormField(
          controller: _mpesa,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: 'M-Pesa number',
            hintText: '2547XXXXXXXX',
            prefixIcon: PhoneCountryButton(controller: _mpesa),
          ),
        ),
        SafaricomNameCheck(controller: _mpesa, ownerIs: OwnerIs.you),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _saveNumber('/wallet/mpesa-phone', 'mpesaPhoneNumber', _mpesa, 'M-Pesa'),
            icon: const Icon(Icons.check),
            label: Text(hasMpesa ? 'Update M-Pesa number' : 'Save M-Pesa number'),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _pochi,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: 'Pochi la Biashara number',
            hintText: '2547XXXXXXXX',
            helperText: 'Leave it empty and Pochi payouts go to your M-Pesa number.',
            prefixIcon: PhoneCountryButton(controller: _pochi),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _saveNumber('/wallet/pochi-phone', 'pochiPhoneNumber', _pochi, 'Pochi'),
            icon: const Icon(Icons.check),
            label: Text(hasPochi ? 'Update Pochi number' : 'Save Pochi number'),
          ),
        ),
      ],
    );
  }

  // Stripe

  Widget _stripeCard(GarbigoPalette p, LinkedState linked) {
    final bank = linked.bank;
    final anything = linked.cards.isNotEmpty || bank.linked;
    return _GatewayCard(
      icon: Icons.credit_card,
      name: 'Stripe',
      blurb: 'Cards for adding money, and a bank account for taking money out.',
      status: anything ? 'Linked' : 'Not linked',
      linked: anything,
      children: [
        const _SubHeading(text: 'Cards'),
        if (linked.cards.isEmpty)
          Text('No card saved yet. A saved card is charged straight away when you deposit with Stripe.',
              style: TextStyle(color: p.textMuted, height: 1.4)),
        for (final card in linked.cards)
          _Row(
            icon: Icons.credit_card,
            title: card.title,
            tag: card.isDefault ? 'Default' : null,
            actions: [
              if (!card.isDefault)
                TextButton(
                  onPressed: linked.busy == 'card-${card.id}'
                      ? null
                      : () => _cardAction(() => ref.read(linkedProvider.notifier).makeDefaultCard(card.id), 'Default card changed'),
                  child: const Text('Make default'),
                ),
              TextButton(
                onPressed: linked.busy == 'card-${card.id}'
                    ? null
                    : () => _cardAction(() => ref.read(linkedProvider.notifier).removeCard(card.id), 'Card removed'),
                child: Text('Remove', style: TextStyle(color: p.danger)),
              ),
            ],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: linked.busy == 'card' ? null : _addCard,
              icon: linked.busy == 'card' ? const _Spinner() : const Icon(Icons.add_card),
              label: Text(_cardIntent == null ? 'Add a card' : 'Open the card page again'),
            ),
            if (_cardIntent != null)
              ElevatedButton.icon(
                onPressed: linked.busy == 'card' ? null : _confirmCard,
                icon: const Icon(Icons.check),
                label: const Text('I have added it'),
              ),
          ],
        ),
        const SizedBox(height: 18),
        const _SubHeading(text: 'Bank account for withdrawals'),
        if (!bank.linked)
          Text('Stripe pays withdrawals into your own bank account. You confirm your details with Stripe once.',
              style: TextStyle(color: p.textMuted, height: 1.4))
        else
          _Row(
            icon: Icons.account_balance_outlined,
            title: bank.description,
            tag: bank.ready ? 'Ready' : 'Verification pending',
            tagTone: bank.ready ? p.success : p.warning,
            actions: const [],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            if (!bank.ready)
              OutlinedButton.icon(
                onPressed: linked.busy == 'bank' ? null : _linkBank,
                icon: linked.busy == 'bank' ? const _Spinner() : const Icon(Icons.account_balance_outlined),
                label: Text(bank.linked ? 'Continue setup with Stripe' : 'Link a bank account'),
              ),
            if (bank.linked && !bank.ready || _bankOpened)
              ElevatedButton.icon(
                onPressed: linked.busy == 'bank' ? null : _refreshBank,
                icon: const Icon(Icons.refresh),
                label: const Text('I have finished, check now'),
              ),
            if (bank.linked)
              TextButton(
                onPressed: linked.busy == 'bank' ? null : _unlinkBank,
                child: Text('Unlink', style: TextStyle(color: p.danger)),
              ),
          ],
        ),
      ],
    );
  }

  // PayPal

  Widget _paypalCard(GarbigoPalette p, WalletInfo wallet, LinkedState linked) {
    final paypal = linked.paypal;
    final hasEmail = (wallet.paypalEmail ?? '').isNotEmpty;
    return _GatewayCard(
      icon: Icons.paypal,
      name: 'PayPal',
      blurb: 'Link your PayPal account to add money in one tap, and give an email to be paid to.',
      status: paypal.linked || hasEmail ? 'Linked' : 'Not linked',
      linked: paypal.linked || hasEmail,
      children: [
        const _SubHeading(text: 'Account for deposits'),
        if (paypal.linked)
          _Row(icon: Icons.verified_user_outlined, title: paypal.email ?? 'PayPal account', tag: 'Linked', actions: [
            TextButton(
              onPressed: linked.busy == 'paypal' ? null : _disconnectPaypal,
              child: Text('Unlink', style: TextStyle(color: p.danger)),
            ),
          ])
        else
          Text('Not linked yet. You approve the link on PayPal, then come back and confirm.',
              style: TextStyle(color: p.textMuted, height: 1.4)),
        if (!paypal.linked) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: linked.busy == 'paypal' ? null : _linkPaypal,
                icon: linked.busy == 'paypal' ? const _Spinner() : const Icon(Icons.link),
                label: Text(_paypalToken == null ? 'Link PayPal' : 'Open PayPal again'),
              ),
              if (_paypalToken != null)
                ElevatedButton.icon(
                  onPressed: linked.busy == 'paypal' ? null : _confirmPaypal,
                  icon: const Icon(Icons.check),
                  label: const Text('I have approved it'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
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
            onPressed: _savePaypalEmail,
            icon: const Icon(Icons.check),
            label: Text(hasEmail ? 'Update email' : 'Save email'),
          ),
        ),
      ],
    );
  }

  // Flutterwave

  Widget _flutterwaveCard(GarbigoPalette p, LinkedState linked) {
    final fw = linked.flutterwave;
    return _GatewayCard(
      icon: Icons.cell_tower,
      name: 'Flutterwave',
      blurb: 'Mobile money across Africa, such as MTN, Airtel, Vodafone and Tigo.',
      status: fw.linked ? 'Linked' : 'Not linked',
      linked: fw.linked,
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
            hintText: 'Include the country code',
            prefixIcon: PhoneCountryButton(controller: _fwPhone),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: linked.busy == 'flutterwave' ? null : _saveFlutterwave,
              icon: linked.busy == 'flutterwave' ? const _Spinner() : const Icon(Icons.check),
              label: Text(fw.linked ? 'Update number' : 'Save number'),
            ),
            if (fw.linked)
              TextButton(
                onPressed: linked.busy == 'flutterwave' ? null : _unlinkFlutterwave,
                child: Text('Remove', style: TextStyle(color: p.danger)),
              ),
          ],
        ),
      ],
    );
  }

  // NOWPayments

  Widget _nowPaymentsCard() {
    return const _GatewayCard(
      icon: Icons.currency_bitcoin,
      name: 'NOWPayments',
      blurb: 'Crypto with USDT, Bitcoin, Ethereum and Litecoin.',
      status: 'Nothing to link',
      linked: false,
      neutral: true,
      children: [
        InfoBanner(
          message: 'Deposits show a fresh address for each payment. For withdrawals you type the wallet address each '
              'time, so a wrong address can never be saved by mistake.',
          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

/// One payment service: its name, whether it is linked, and the controls to link it.
class _GatewayCard extends StatelessWidget {
  const _GatewayCard({
    required this.icon,
    required this.name,
    required this.blurb,
    required this.status,
    required this.linked,
    required this.children,
    this.neutral = false,
  });

  final IconData icon;
  final String name;
  final String blurb;
  final String status;
  final bool linked;
  final bool neutral;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = neutral ? p.textMuted : (linked ? p.success : p.textMuted);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tint(p.surface, 0.7),
        borderRadius: BorderRadius.circular(p.radius),
        border: Border.all(color: linked ? tint(p.success, 0.5) : p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: p.primarySoft, shape: BoxShape.circle),
                child: Icon(icon, color: p.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(color: p.textStrong, fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: tint(tone, 0.14),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: tint(tone, 0.45)),
                ),
                child: Text(status, style: TextStyle(color: tone, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(blurb, style: TextStyle(color: p.textMuted, height: 1.4)),
          const SizedBox(height: 14),
          ...children,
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
      child: Text(text, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 4,
        children: [
          Icon(icon, size: 20, color: p.textMuted),
          Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
          if (tag != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: tint(tone, 0.14), borderRadius: BorderRadius.circular(4)),
              child: Text(tag!, style: TextStyle(color: tone, fontSize: 12, fontWeight: FontWeight.w700)),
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
  Widget build(BuildContext context) => const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2));
}
