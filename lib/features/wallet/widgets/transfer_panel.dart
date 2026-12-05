import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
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
  final _email = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _outcome;
  bool _outcomeOk = false;

  @override
  void dispose() {
    _email.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    final result = await ref.read(walletProvider.notifier).transfer(
          recipientEmail: _email.text.trim(),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final busy = ref.watch(walletProvider.select((s) => s.busy));
    final rates = ref.watch(currencyRatesProvider).valueOrNull ?? CurrencyRates.fallback;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Send to another wallet',
          subtitle: 'Use the email of the person you are paying',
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
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Recipient email',
                  prefixIcon: Icon(Icons.alternate_email),
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty || !text.contains('@')) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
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
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: (busy || widget.frozen) ? null : _send,
            icon: busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: p.onPrimary),
                  )
                : const Icon(Icons.send),
            label: const Text('Send money'),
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
