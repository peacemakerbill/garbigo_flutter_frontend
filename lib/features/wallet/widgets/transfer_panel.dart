import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/person_search_field.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart' show ChatPerson;
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

class TransferPanel extends ConsumerStatefulWidget {
  const TransferPanel({
    super.key,
    required this.currency,
    required this.frozen,
    this.preferredCurrency = 'USD',
  });

  /// The currency the wallet holds and transfers move in (USD).
  final String currency;
  final bool frozen;

  /// The person's default currency, used to show what a transfer comes to.
  final String preferredCurrency;

  @override
  ConsumerState<TransferPanel> createState() => _TransferPanelState();
}

class _TransferPanelState extends ConsumerState<TransferPanel> {
  final _formKey = GlobalKey<FormState>();
  ChatPerson? _recipient;
  String? _recipientError;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _outcome;
  bool _outcomeOk = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final formOk = _formKey.currentState!.validate();
    final recipient = _recipient;
    if (recipient == null || recipient.email.trim().isEmpty) {
      setState(() => _recipientError = recipient == null
          ? 'Choose who to pay'
          : '${recipient.name} has no email the wallet can use. Ask them for it, or pick someone else.');
      return;
    }
    if (!formOk) return;
    final result = await ref.read(walletProvider.notifier).transfer(
          recipientEmail: recipient.email.trim(),
          amount: double.parse(_amount.text.trim()),
          description: _note.text.trim(),
        );
    if (!mounted) return;
    setState(() {
      _outcome = result.message.isEmpty
          ? (result.success ? 'Transfer complete' : 'Transfer failed')
          : result.message;
      _outcomeOk = result.success;
    });
    Helpers.showToast(_outcome!, isError: !result.success);
    if (result.success) {
      _amount.clear();
      _note.clear();
      setState(() => _recipient = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final busy = ref.watch(walletProvider.select((s) => s.busy));
    final rates = ref.watch(currencyRatesProvider).value ?? CurrencyRates.fallback;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Send to another wallet',
          subtitle: 'Search for the person you are paying by name, username or email',
        ),
        const SizedBox(height: 18),
        if (widget.frozen)
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: InfoBanner(
              message: 'Your wallet is frozen, so transfers are switched off.',
              icon: Icons.lock_outline,
            ),
          ),
        Form(
          key: _formKey,
          child: Column(
            children: [
              PersonSearchField(
                label: 'Pay to',
                selected: _recipient,
                allowEmail: true,
                errorText: _recipientError,
                onSelected: (person) => setState(() {
                  _recipient = person;
                  _recipientError = null;
                }),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Amount in ${widget.currency}',
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
                validator: (value) {
                  final amount = double.tryParse((value ?? '').trim());
                  if (amount == null || amount <= 0) {
                    return 'Enter an amount above zero';
                  }
                  return null;
                },
              ),
              AmountEquivalent(
                controller: _amount,
                currency: widget.currency,
                rates: rates,
                target: widget.preferredCurrency,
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
        const SizedBox(height: 8),
        FormSubmit(
          label: 'Send money',
          icon: Icons.send,
          busy: busy,
          onPressed: (busy || widget.frozen) ? null : _send,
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
