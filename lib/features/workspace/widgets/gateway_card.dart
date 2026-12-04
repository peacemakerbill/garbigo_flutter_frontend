import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart' show Pill;
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/record_details.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// What each payment provider is called and drawn as.
class GatewayKind {
  const GatewayKind(this.code, this.label, this.icon, this.path);

  final String code;
  final String label;
  final IconData icon;

  /// The path segment that checks only this provider.
  final String path;
}

const List<GatewayKind> gatewayKinds = [
  GatewayKind('MPESA', 'M-Pesa', Icons.phone_iphone, 'mpesa'),
  GatewayKind('STRIPE', 'Stripe', Icons.credit_card, 'stripe'),
  GatewayKind('PAYPAL', 'PayPal', Icons.account_balance_outlined, 'paypal'),
  GatewayKind('FLUTTERWAVE', 'Flutterwave', Icons.public, 'flutterwave'),
  GatewayKind('NOWPAYMENTS', 'Crypto (NOWPayments)', Icons.currency_bitcoin, 'nowpayments'),
];

GatewayKind gatewayKindFor(String code) {
  final upper = code.toUpperCase();
  for (final kind in gatewayKinds) {
    if (kind.code == upper) return kind;
  }
  return GatewayKind(upper, humanKey(upper), Icons.payments_outlined, upper.toLowerCase());
}

String gatewayWords(String raw) {
  final spaced = raw
      .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll('_', ' ')
      .trim()
      .toLowerCase();
  if (spaced.isEmpty) return raw;
  return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
}

/// The figures of one currency, with the main one picked out.
class _Figures {
  _Figures(this.currency, this.amounts, this.mainKey);

  final String currency;
  final Map<String, double> amounts;
  final String mainKey;

  static _Figures? from(Map entry) {
    final raw = entry['amounts'];
    if (raw is! Map) return null;
    final amounts = <String, double>{};
    raw.forEach((key, value) => amounts[key.toString()] = asDouble(value));
    if (amounts.isEmpty) return null;
    final main = amounts.keys.firstWhere(
      (k) => k.toLowerCase().contains('available'),
      orElse: () => amounts.keys.first,
    );
    return _Figures((entry['currency'] ?? '').toString().toUpperCase(), amounts, main);
  }
}

List<_Figures> _figuresOf(Json? row) {
  final out = <_Figures>[];
  for (final entry in (row?['balances'] as List? ?? const []).whereType<Map>()) {
    final f = _Figures.from(entry);
    if (f != null) out.add(f);
  }
  return out;
}

String gatewayStatus(Json? row) => (row?['status'] ?? '').toString();

Color gatewayTone(GarbigoPalette p, String status) => switch (status) {
      'AVAILABLE' => p.success,
      'PENDING_ASYNC' => p.warning,
      'ERROR' => p.danger,
      _ => p.textMuted,
    };

String gatewayPill(String status, {bool loading = false}) => switch (status) {
      'AVAILABLE' => 'Available',
      'PENDING_ASYNC' => 'Waiting',
      'ERROR' => 'Problem',
      _ => loading ? 'Checking' : 'No data',
    };

/// The "Invalid IP" refusal NOWPayments gives when this server's address is not on the key's allowed list.
bool isIpRefusal(String message) {
  final m = message.toLowerCase();
  return m.contains('does not accept requests from the address') || m.contains('invalid ip') || m.contains('whitelist');
}

String? ipFromMessage(String message) {
  final match = RegExp(r'address\s+([0-9a-fA-F:.]+?)[.\s]').firstMatch(message) ?? RegExp(r'Invalid IP\s*-\s*([0-9a-fA-F:.]+)').firstMatch(message);
  return match?.group(1);
}

/// One provider at a glance. Every card is the same height whatever the provider says, shows one headline figure and
/// says how many more there are; tapping opens everything.
class GatewayCard extends StatelessWidget {
  const GatewayCard({
    super.key,
    required this.kind,
    required this.row,
    required this.onTap,
    this.saved = false,
    this.loading = false,
    this.height = 176,
  });

  final GatewayKind kind;
  final Json? row;
  final VoidCallback onTap;
  final bool saved;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = gatewayStatus(row);
    final tone = gatewayTone(p, status);
    final figures = _figuresOf(row);
    final dynamic stamp = row?[saved ? 'lastUpdated' : 'fetchedAt'];
    final when = DateTime.tryParse((stamp ?? '').toString())?.toLocal();

    String headline;
    String headlineLabel;
    String more = '';
    if (status == 'ERROR') {
      headline = 'Not available';
      headlineLabel = 'PROVIDER SAID NO';
      final message = (row?['message'] ?? '').toString();
      more = isIpRefusal(message) ? 'Server address is not allowed yet' : 'Tap to see why';
    } else if (status == 'PENDING_ASYNC') {
      headline = 'Waiting';
      headlineLabel = 'ANSWER IS ON ITS WAY';
      more = 'Fills in by itself';
    } else if (figures.isNotEmpty) {
      final first = figures.first;
      headline = formatMoney(first.amounts[first.mainKey] ?? 0, first.currency);
      headlineLabel = '${gatewayWords(first.mainKey)} ${first.currency}'.toUpperCase();
      final extraFigures = first.amounts.length - 1;
      final extraCurrencies = figures.length - 1;
      final bits = <String>[
        if (extraCurrencies > 0) '+$extraCurrencies more ${extraCurrencies == 1 ? 'currency' : 'currencies'}',
        if (extraFigures > 0) '+$extraFigures more ${extraFigures == 1 ? 'figure' : 'figures'}',
      ];
      more = bits.join('  ');
    } else {
      headline = loading ? 'Checking' : 'No data';
      headlineLabel = 'BALANCE';
      more = loading ? 'Asking the provider' : 'Tap to check now';
    }

    return SizedBox(
      height: height,
      child: Panel(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular((p.radius * 0.6).clamp(3.0, 12.0).toDouble()),
                  ),
                  child: Icon(kind.icon, color: p.primary, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    kind.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textStrong,
                      fontFamily: p.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                ),
                Pill(gatewayPill(status, loading: loading), color: tone),
              ],
            ),
            const Spacer(),
            Text(
              headlineLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textMuted, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                headline,
                maxLines: 1,
                style: TextStyle(
                  color: status == 'ERROR' ? p.danger : p.textStrong,
                  fontFamily: p.displayFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 25,
                  letterSpacing: -0.5,
                  height: 1.1,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              more.isEmpty ? ' ' : more,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.primary, fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    when == null ? (saved ? 'Never saved' : 'Not checked yet') : '${saved ? 'Saved' : 'Checked'} ${formatWhen(when)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 11.5),
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: p.textMuted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One currency: the main figure large, the others as quiet rows.
class GatewayCurrencyBlock extends StatelessWidget {
  const GatewayCurrencyBlock({super.key, required this.entry});

  final Map entry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final figures = _Figures.from(entry);
    if (figures == null) return const SizedBox.shrink();
    final others = figures.amounts.entries.where((e) => e.key != figures.mainKey).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular((p.radius * 0.8).clamp(4.0, 14.0).toDouble()),
        border: Border.all(color: p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${gatewayWords(figures.mainKey)}  ${figures.currency}'.toUpperCase(),
            style: TextStyle(color: p.textMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(figures.amounts[figures.mainKey] ?? 0, figures.currency),
              style: TextStyle(
                color: p.textStrong,
                fontFamily: p.displayFont,
                fontWeight: FontWeight.w700,
                fontSize: 28,
                letterSpacing: -0.5,
              ),
            ),
          ),
          for (final e in others)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(child: Text(gatewayWords(e.key), style: TextStyle(color: p.textMuted, fontSize: 13))),
                  Text(
                    formatMoney(e.value, figures.currency),
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The full picture for one provider: every currency and figure, when it was checked, and what to do when the provider
/// refused. [onCheck] and [onHistory] are optional so the same window serves the overview and the gateway page.
Future<void> showGatewayDetails(
  BuildContext context, {
  required GatewayKind kind,
  required Json? row,
  bool saved = false,
  Future<void> Function()? onCheck,
  VoidCallback? onHistory,
}) {
  final p = context.palette;
  final status = gatewayStatus(row);
  final tone = gatewayTone(p, status);
  final message = (row?['message'] ?? '').toString();
  final dynamic stamp = row?[saved ? 'lastUpdated' : 'fetchedAt'];
  final when = DateTime.tryParse((stamp ?? '').toString())?.toLocal();
  final blocks = (row?['balances'] as List? ?? const []).whereType<Map>().toList();

  final extra = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (status == 'ERROR') _ProblemCard(message: message, kind: kind),
      if (status == 'PENDING_ASYNC')
        InfoBanner(
          message: 'Safaricom sends the balance back a moment after you ask. Check again in a few seconds.',
          icon: Icons.hourglass_top,
          tone: p.warning,
        ),
      if (status == 'AVAILABLE' && blocks.isEmpty)
        Text('The provider answered with no balances.', style: TextStyle(color: p.textMuted)),
      for (var i = 0; i < blocks.length; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        GatewayCurrencyBlock(entry: blocks[i]),
      ],
      if (row == null) Text('Nothing is on record for this provider yet.', style: TextStyle(color: p.textMuted)),
    ],
  );

  return showDetailsDialog(
    context,
    title: kind.label,
    subtitle: when == null ? 'Not checked yet' : '${saved ? 'Saved' : 'Checked'} ${formatWhen(when)}',
    icon: kind.icon,
    badges: [Pill(gatewayPill(status), color: tone)],
    extra: extra,
    lines: [
      if ((row?['conversationId'] ?? '').toString().isNotEmpty) DetailLine('Reference', row!['conversationId'].toString()),
    ],
    actions: [
      if (onHistory != null)
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context, rootNavigator: true).pop();
            onHistory();
          },
          icon: const Icon(Icons.history, size: 18),
          label: const Text('History'),
        ),
      if (onCheck != null)
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context, rootNavigator: true).pop();
            onCheck();
          },
          icon: const Icon(Icons.refresh, size: 18),
          label: Text(kind.code == 'MPESA' ? 'Ask again' : 'Check now'),
        ),
    ],
  );
}

class _ProblemCard extends StatelessWidget {
  const _ProblemCard({required this.message, required this.kind});

  final String message;
  final GatewayKind kind;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ipRefusal = isIpRefusal(message);
    final ip = ipFromMessage(message);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint(p.danger, 0.1),
        borderRadius: BorderRadius.circular((p.radius * 0.8).clamp(4.0, 14.0).toDouble()),
        border: Border.all(color: tint(p.danger, 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, color: p.danger, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ipRefusal ? '${kind.label} does not trust this server yet' : '${kind.label} could not answer',
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            message.isEmpty ? 'The provider did not answer.' : message,
            style: TextStyle(color: p.textStrong, height: 1.45, fontSize: 13.5),
          ),
          if (ipRefusal) ...[
            const SizedBox(height: 10),
            Text(
              'This cannot be fixed from inside Garbigo. The provider keeps a list of server addresses allowed to use '
              'the API key, and this server is not on it. Add the address below to that list on the provider side, '
              'confirm with the code they send, then check again.',
              style: TextStyle(color: p.textMuted, height: 1.45, fontSize: 12.5),
            ),
            if (ip != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: p.outline),
                    ),
                    child: SelectableText(ip, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: ip));
                      Toaster.success('Address copied. Paste it into the provider whitelist.');
                    },
                    icon: const Icon(Icons.copy_outlined, size: 16),
                    label: const Text('Copy address'),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}
