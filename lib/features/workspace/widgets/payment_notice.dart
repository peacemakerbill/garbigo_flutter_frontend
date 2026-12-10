import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Who is looking at a request. The same payment problem is explained differently to each.
enum RequestAudience { client, collector, staff }

/// Plain words for a payment status, so a badge says what happened instead of just "Failed".
String paymentLabel(String status) {
  switch (status.toUpperCase()) {
    case 'FAILED':
      return 'Payment failed';
    case 'UNPAID':
      return 'Not paid yet';
    case 'PENDING':
      return 'Payment processing';
    case 'PAID':
      return 'Paid';
    case 'REFUNDED':
      return 'Refunded';
  }
  return prettyEnum(status);
}

/// The signed in person's wallet, read once and shared by every card on the screen that needs it.
final _noticeWalletProvider = FutureProvider.autoDispose<Json>((ref) async {
  try {
    final body = await sendRequest(ref.read(walletDioProvider), 'GET', '/wallet');
    return asJson(body);
  } catch (_) {
    return <String, dynamic>{};
  }
});

/// The box under a request that explains its payment: what happened, why it probably happened and what to do next. It
/// returns nothing for a request that has no payment problem to explain.
Widget? requestPaymentNotice(BuildContext context, Json row, bool inDialog, RequestAudience audience) {
  if ((row['status'] ?? '').toString().toUpperCase() == 'CANCELLED') return null;
  if (row['quotedPrice'] == null) return null;
  final pay = (row['paymentStatus'] ?? '').toString().toUpperCase();
  final hasCollector = (row['collectorId'] ?? '').toString().isNotEmpty;
  final show = pay == 'FAILED' ||
      pay == 'PENDING' ||
      (pay == 'UNPAID' && audience == RequestAudience.client && hasCollector);
  if (!show) return null;
  return PaymentNotice(row: row, audience: audience, inDialog: inDialog);
}

class PaymentNotice extends ConsumerWidget {
  const PaymentNotice({super.key, required this.row, required this.audience, required this.inDialog});

  final Json row;
  final RequestAudience audience;
  final bool inDialog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final pay = (row['paymentStatus'] ?? '').toString().toUpperCase();
    final currency = (row['currency'] ?? 'USD').toString();
    final price = asDouble(row['quotedPrice']);
    final priceText = money(price, currency);
    final client = audience == RequestAudience.client;

    late final Color tone;
    late final IconData icon;
    late final String title;
    final body = <String>[];
    var steps = <String>[];

    if (pay == 'FAILED') {
      tone = p.danger;
      icon = Icons.error_outline;
      title = 'Payment failed';
      if (client) {
        body.add('Your wallet could not pay $priceText for this request, so the collector has not been paid.');
        final wallet = ref.watch(_noticeWalletProvider).value;
        if (wallet != null) {
          final balance = wallet['balance'];
          final walletCurrency = (wallet['currency'] ?? currency).toString();
          if (wallet.isNotEmpty && balance == null) {
            body.add('You do not have a wallet yet. Open the wallet to create one and add money.');
          } else if (balance != null) {
            final have = asDouble(balance);
            if (walletCurrency.toUpperCase() != currency.toUpperCase()) {
              body.add('Your wallet shows ${money(have, walletCurrency)}. The most common reason is a balance that is too low.');
            } else if (have < price) {
              body.add(
                'Your wallet has ${money(have, currency)} but this request costs $priceText. '
                'You need at least ${money(price - have, currency)} more.',
              );
            } else {
              body.add(
                'Your wallet has ${money(have, currency)}, which covers the price, so the wallet may have been busy for a moment or is limited. '
                'Try again, and report a problem if it fails again.',
              );
            }
          }
        } else {
          body.add('The most common reason is a wallet balance that is lower than the price.');
        }
        steps = [
          'Add money to your wallet with M-Pesa, a card, PayPal or another method.',
          'Come back here and tap Retry payment.',
        ];
      } else if (audience == RequestAudience.collector) {
        body.add('The client\'s payment of $priceText did not go through, so you have not been paid yet.');
        steps = [
          'The client has been told to add money to their wallet and retry.',
          'You are paid as soon as the payment succeeds. You can message the client from their profile.',
        ];
      } else {
        body.add('The client\'s wallet could not pay $priceText. The usual reason is not enough balance, or an account that cannot send money.');
        steps = [
          'Ask the client to add money and tap Retry payment.',
          'Open Finance and then Garbigo ledger to see the attempt.',
        ];
      }
    } else if (pay == 'PENDING') {
      tone = p.warning;
      icon = Icons.hourglass_top;
      title = 'Payment is being processed';
      body.add(client
          ? 'We are paying $priceText from your wallet. This normally takes a few seconds.'
          : 'A payment of $priceText is being processed.');
      steps = ['Refresh the page in a moment. If it stays like this for a long time, report a problem.'];
    } else {
      tone = p.primary;
      icon = Icons.payments_outlined;
      title = 'Ready to pay';
      body.add('Pay $priceText from your wallet to confirm this job. Make sure your balance covers it.');
    }

    final canFund = client && pay != 'PENDING';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint(tone, 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tint(tone, 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tone, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: tone, fontWeight: FontWeight.w800, fontSize: 14.5)),
                for (final line in body)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(line, style: TextStyle(color: p.textStrong, fontSize: 13, height: 1.35)),
                  ),
                if (steps.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (var i = 0; i < steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 20,
                            child: Text(
                              client && pay == 'FAILED' ? '${i + 1}.' : '-',
                              style: TextStyle(color: p.textMuted, fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Expanded(
                            child: Text(steps[i], style: TextStyle(color: p.textStrong, fontSize: 13, height: 1.35)),
                          ),
                        ],
                      ),
                    ),
                ],
                if (canFund) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      if (inDialog) Navigator.of(context, rootNavigator: true).pop();
                      openWallet(context);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tone,
                      side: BorderSide(color: tint(tone, 0.6)),
                    ),
                    icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
                    label: const Text('Add money to wallet'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown right after a payment attempt is refused, in place of a toast that disappears before it can be read.
Future<void> showPaymentFailedDialog(BuildContext context, String message) {
  final cleaned = message.replaceFirst(RegExp(r'^\s*Payment failed:\s*', caseSensitive: false), '').trim();
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final p = dialogContext.palette;
      return AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Icon(Icons.error_outline, color: p.danger),
            const SizedBox(width: 10),
            const Expanded(child: Text('Payment failed')),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (cleaned.isNotEmpty) ...[
                Text('What the wallet said', style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(cleaned, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
              ],
              Text('What to do', style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('1. Add money to your wallet with M-Pesa, a card, PayPal or another method.', style: TextStyle(color: p.textStrong)),
              const SizedBox(height: 2),
              Text('2. Come back to this request and tap Retry payment.', style: TextStyle(color: p.textStrong)),
              const SizedBox(height: 10),
              Text(
                'The collector has not been paid. The request stays as it is until the payment goes through.',
                style: TextStyle(color: p.textMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Close')),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              openWallet(context);
            },
            icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
            label: const Text('Add money'),
          ),
        ],
      );
    },
  );
}
