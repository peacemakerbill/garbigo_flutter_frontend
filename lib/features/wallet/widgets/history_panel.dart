import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

enum _Kind { deposit, withdrawal, transfer, other }

/// What an activity row is about, kept in one shape so the list, the filters and the detail view all read the same thing.
class _Entry {
  const _Entry({
    required this.kind,
    required this.title,
    required this.amount,
    required this.currency,
    required this.positive,
    required this.status,
    required this.when,
    this.gateway,
    this.reference,
    this.providerReference,
    this.destination,
    this.note,
    this.failureReason,
    this.extra = const [],
    this.otherPersonId,
    this.otherPersonEmail,
    this.otherPersonLabel,
    this.id = '',
  });

  final _Kind kind;
  final String id;
  final String title;
  final double amount;
  final String currency;
  final bool positive;
  final String status;
  final DateTime? when;

  /// Key of the payment service, such as mpesa or stripe, or null when the row has none.
  final String? gateway;
  final String? reference;
  final String? providerReference;
  final String? destination;
  final String? note;
  final String? failureReason;

  /// More label and value pairs for the detail view, such as what was charged and what was paid out.
  final List<(String, String)> extra;
  final String? otherPersonId;
  final String? otherPersonEmail;
  final String? otherPersonLabel;

  IconData get icon {
    switch (kind) {
      case _Kind.deposit:
        return Icons.south_west;
      case _Kind.withdrawal:
        return Icons.north_east;
      case _Kind.transfer:
        return positive ? Icons.south_west : Icons.send_outlined;
      case _Kind.other:
        return Icons.receipt_long_outlined;
    }
  }

  String get kindLabel {
    switch (kind) {
      case _Kind.deposit:
        return 'Deposit';
      case _Kind.withdrawal:
        return 'Withdrawal';
      case _Kind.transfer:
        return positive ? 'Transfer received' : 'Transfer sent';
      case _Kind.other:
        return 'Other';
    }
  }

  /// done, failed or pending, whatever the status is called by the part of the wallet it came from.
  String get bucket => _bucketOf(status);

  /// Only a deposit or withdrawal that is still waiting can be checked with its payment service.
  bool get canReconcile => (kind == _Kind.deposit || kind == _Kind.withdrawal) && bucket == 'pending' && id.isNotEmpty;

  /// The word the wallet service uses in its address for this kind of record.
  String get reconcileKind => kind == _Kind.deposit ? 'deposit' : 'withdrawal';
}

String _bucketOf(String status) {
  switch (status.toUpperCase()) {
    case 'SUCCESS':
    case 'COMPLETED':
      return 'done';
    case 'FAILED':
    case 'CANCELLED':
    case 'REJECTED':
      return 'failed';
    default:
      return 'pending';
  }
}

const Map<String, String> _gatewayNames = {
  'mpesa': 'M-Pesa',
  'stripe': 'Stripe',
  'paypal': 'PayPal',
  'flutterwave': 'Flutterwave',
  'nowpayments': 'NOWPayments',
};

String? _gatewayKey(String? provider) {
  final upper = (provider ?? '').toUpperCase();
  if (upper.isEmpty) return null;
  if (upper.contains('MPESA') || upper.contains('M-PESA') || upper.contains('POCHI')) return 'mpesa';
  if (upper.contains('STRIPE')) return 'stripe';
  if (upper.contains('PAYPAL')) return 'paypal';
  if (upper.contains('FLUTTERWAVE')) return 'flutterwave';
  if (upper.contains('NOW')) return 'nowpayments';
  return upper.toLowerCase();
}

String _gatewayLabel(String? key) => key == null ? '' : (_gatewayNames[key] ?? key);

/// Everything the wallet knows about money moving, one tappable list with filters, and a detail view for each row.
class HistoryPanel extends ConsumerStatefulWidget {
  const HistoryPanel({super.key});

  @override
  ConsumerState<HistoryPanel> createState() => _HistoryPanelState();
}

class _HistoryPanelState extends ConsumerState<HistoryPanel> {
  _Kind? _kind;
  String? _bucket;
  String? _gateway;
  final Set<String> _checking = {};
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<_Entry> _entries(WalletState state) {
    final entries = <_Entry>[];

    for (final item in state.deposits) {
      final key = _gatewayKey(item.provider);
      entries.add(_Entry(
        kind: _Kind.deposit,
        id: item.id,
        title: 'Deposit via ${_gatewayLabel(key)}',
        amount: item.amount,
        currency: item.currency,
        positive: true,
        status: item.status,
        when: item.createdAt,
        gateway: key,
        reference: item.reference,
        providerReference: item.providerReference,
        failureReason: item.failureReason,
        extra: [
          if (item.channel != null) ('Channel', item.channel!),
          if (item.payAmount != null && item.payCurrency != null)
            ('Crypto amount', '${item.payAmount} ${item.payCurrency!.toUpperCase()}'),
          if (item.payAddress != null) ('Crypto address', item.payAddress!),
        ],
      ));
    }

    for (final item in state.withdrawals) {
      final key = _gatewayKey(item.provider);
      final paidOut = item.nativeAmount != null && item.nativeCurrency != null
          ? formatMoney(item.nativeAmount!, item.nativeCurrency!)
          : null;
      entries.add(_Entry(
        kind: _Kind.withdrawal,
        id: item.id,
        title: 'Withdrawal to ${_gatewayLabel(key)}',
        amount: item.amount,
        currency: item.currency,
        positive: false,
        status: item.status,
        when: item.createdAt,
        gateway: key,
        reference: item.reference,
        providerReference: item.providerReference,
        destination: item.destination,
        failureReason: item.failureReason,
        extra: [
          if (item.totalDebited != null) ('Charged to wallet', formatMoney(item.totalDebited!, item.currency)),
          if (paidOut != null) ('Paid out', paidOut),
          if (item.channel != null) ('Channel', item.channel!),
        ],
      ));
    }

    for (final item in state.transfers) {
      final sent = item.isSent;
      entries.add(_Entry(
        kind: _Kind.transfer,
        id: item.id,
        title: sent ? 'Sent to ${item.recipientEmail ?? 'recipient'}' : 'Received from ${item.senderEmail ?? 'sender'}',
        amount: item.amount,
        currency: item.currency,
        positive: !sent,
        status: item.status,
        when: item.createdAt,
        reference: item.reference,
        note: item.description,
        failureReason: item.failureReason,
        otherPersonId: sent ? item.recipientId : item.senderId,
        otherPersonEmail: sent ? item.recipientEmail : item.senderEmail,
        otherPersonLabel: sent ? 'Sent to' : 'Received from',
      ));
    }

    for (final item in state.transactions) {
      if (item.type == 'DEPOSIT' || item.type == 'TRANSFER') continue;
      // Withdrawals are listed above with far more detail. Showing the ledger copy too would list each one twice.
      if (state.withdrawalsLoaded && (item.type == 'WITHDRAWAL' || item.type == 'DISBURSEMENT')) continue;
      entries.add(_Entry(
        kind: item.type == 'WITHDRAWAL' || item.type == 'DISBURSEMENT' ? _Kind.withdrawal : _Kind.other,
        id: item.id,
        title: _titleFor(item),
        amount: item.amount,
        currency: item.currency,
        positive: item.type == 'REFUND',
        status: item.status,
        when: item.createdAt,
        note: item.description,
      ));
    }

    entries.sort((a, b) {
      final left = a.when ?? DateTime.fromMillisecondsSinceEpoch(0);
      final right = b.when ?? DateTime.fromMillisecondsSinceEpoch(0);
      return right.compareTo(left);
    });
    return entries;
  }

  String _titleFor(TransactionItem item) {
    switch (item.type) {
      case 'PAYMENT':
        return 'Payment';
      case 'WITHDRAWAL':
        return 'Withdrawal';
      case 'DISBURSEMENT':
        return 'Payout';
      case 'REFUND':
        return 'Refund';
      default:
        return item.type;
    }
  }

  bool _matches(_Entry e) {
    if (_kind != null && e.kind != _kind) return false;
    if (_bucket != null && e.bucket != _bucket) return false;
    if (_gateway != null && e.gateway != _gateway) return false;
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [
      e.title,
      e.reference,
      e.providerReference,
      e.destination,
      e.note,
      e.otherPersonEmail,
      e.id,
    ].whereType<String>().join(' ').toLowerCase();
    return haystack.contains(q);
  }

  bool get _filtering => _kind != null || _bucket != null || _gateway != null || _search.text.trim().isNotEmpty;

  void _clear() => setState(() {
        _kind = null;
        _bucket = null;
        _gateway = null;
        _search.clear();
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(walletProvider);
    final all = _entries(state);
    final rows = all.where(_matches).toList();

    int count(_Kind? kind) => kind == null ? all.length : all.where((e) => e.kind == kind).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: PanelTitle(
                title: 'Activity',
                subtitle: 'Everything that moved through your wallet. Tap a row for its details.',
              ),
            ),
            IconButton(
              tooltip: 'Reload',
              onPressed: state.historyLoading ? null : () => ref.read(walletProvider.notifier).loadHistory(),
              icon: Icon(Icons.refresh, color: p.primary),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterPill(label: 'All', count: count(null), selected: _kind == null, onTap: () => setState(() => _kind = null)),
              const SizedBox(width: 8),
              _FilterPill(
                  label: 'Deposits',
                  count: count(_Kind.deposit),
                  selected: _kind == _Kind.deposit,
                  onTap: () => setState(() => _kind = _Kind.deposit)),
              const SizedBox(width: 8),
              _FilterPill(
                  label: 'Withdrawals',
                  count: count(_Kind.withdrawal),
                  selected: _kind == _Kind.withdrawal,
                  onTap: () => setState(() => _kind = _Kind.withdrawal)),
              const SizedBox(width: 8),
              _FilterPill(
                  label: 'Transfers',
                  count: count(_Kind.transfer),
                  selected: _kind == _Kind.transfer,
                  onTap: () => setState(() => _kind = _Kind.transfer)),
              const SizedBox(width: 8),
              _FilterPill(
                  label: 'Other',
                  count: count(_Kind.other),
                  selected: _kind == _Kind.other,
                  onTap: () => setState(() => _kind = _Kind.other)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 260,
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search reference, name or number',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          iconSize: 16,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(_search.clear),
                          icon: const Icon(Icons.close),
                        ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
            _FilterMenu<String?>(
              label: 'Status',
              value: _bucket,
              options: const {null: 'Any status', 'pending': 'Pending', 'done': 'Completed', 'failed': 'Failed'},
              onChanged: (value) => setState(() => _bucket = value),
            ),
            _FilterMenu<String?>(
              label: 'Service',
              value: _gateway,
              options: {null: 'Any service', for (final entry in _gatewayNames.entries) entry.key: entry.value},
              onChanged: (value) => setState(() => _gateway = value),
            ),
            if (_filtering)
              TextButton(
                style: compactButton(context),
                onPressed: _clear,
                child: const Text('Clear filters'),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (state.historyLoading && all.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator(color: p.primary)),
          )
        else if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                Icon(Icons.inbox_outlined, size: 40, color: p.textMuted),
                const SizedBox(height: 10),
                Text(
                  _filtering ? 'Nothing matches these filters' : 'Nothing here yet',
                  style: TextStyle(color: p.textMuted),
                ),
              ],
            ),
          )
        else
          for (final entry in rows)
            _EntryTile(
              entry: entry,
              onTap: () => _showDetail(context, entry),
              checking: _checking.contains(entry.id),
              onReconcile: entry.canReconcile ? () => _reconcile(entry) : null,
            ),
      ],
    );
  }

  void _showDetail(BuildContext context, _Entry entry) {
    showDialog<void>(context: context, builder: (_) => _DetailDialog(entry: entry));
  }

  /// Checks one pending row with its payment service and says what came of it.
  Future<void> _reconcile(_Entry entry) async {
    if (_checking.contains(entry.id)) return;
    setState(() => _checking.add(entry.id));
    final outcome = await ref.read(walletProvider.notifier).reconcile(entry.reconcileKind, entry.id);
    if (!mounted) return;
    setState(() => _checking.remove(entry.id));
    Helpers.showToast(outcome.message, isError: outcome.status == 'FAILED');
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.count, required this.selected, required this.onTap});

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? tint(p.primary, 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? tint(p.primary, 0.55) : p.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? p.textStrong : p.textMuted,
              ),
            ),
            const SizedBox(width: 6),
            Text('$count', style: TextStyle(fontSize: 12, color: selected ? p.primary : p.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// A small drop down for one filter. [options] maps each value to what the person reads.
class _FilterMenu<T> extends StatelessWidget {
  const _FilterMenu({required this.label, required this.value, required this.options, required this.onChanged});

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.outline),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          icon: Icon(Icons.arrow_drop_down, color: p.textMuted),
          style: TextStyle(color: p.textStrong, fontSize: 13, fontFamily: p.bodyFont),
          items: [
            for (final option in options.entries) DropdownMenuItem<T>(value: option.key, child: Text(option.value)),
          ],
          onChanged: (picked) => onChanged(picked as T),
        ),
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.onTap, this.onReconcile, this.checking = false});

  final _Entry entry;
  final VoidCallback onTap;

  /// Set on a pending deposit or withdrawal, which gets a Reconcile button.
  final VoidCallback? onReconcile;
  final bool checking;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = entry.positive ? p.success : p.textStrong;
    final gateway = _gatewayLabel(entry.gateway);
    final subtitle = [
      formatWhen(entry.when),
      if (gateway.isNotEmpty && entry.kind != _Kind.deposit && entry.kind != _Kind.withdrawal) gateway,
    ].where((s) => s.isNotEmpty).join('  ·  ');
    final radius = BorderRadius.circular((p.radius * 0.7).clamp(4.0, 14.0).toDouble());
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: tint(p.surface, 0.6),
            borderRadius: radius,
            border: Border.all(color: tint(p.outline, 0.8)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint(entry.positive ? p.success : p.primary, 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(entry.icon, size: 17, color: entry.positive ? p.success : p.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textStrong, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted, fontSize: 12)),
                    if (onReconcile != null) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 30,
                        child: OutlinedButton.icon(
                          style: compactButton(context).merge(OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                            textStyle: TextStyle(fontFamily: p.bodyFont, fontWeight: FontWeight.w600, fontSize: 12.5),
                          )),
                          onPressed: checking ? null : onReconcile,
                          icon: checking
                              ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.sync, size: 14),
                          label: Text(checking ? 'Checking' : 'Reconcile'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${entry.positive ? '+' : '-'} ${formatMoney(entry.amount, entry.currency)}',
                    style: TextStyle(color: tone, fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  StatusChip(status: entry.status),
                ],
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, size: 18, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The full record of one row: who, what, which service, every reference, and why it failed if it did.
class _DetailDialog extends ConsumerStatefulWidget {
  const _DetailDialog({required this.entry});

  final _Entry entry;

  @override
  ConsumerState<_DetailDialog> createState() => _DetailDialogState();
}

class _DetailDialogState extends ConsumerState<_DetailDialog> {
  bool _checking = false;
  ReconcileOutcome? _outcome;

  _Entry get entry => widget.entry;

  /// The status shown: what the check settled it as, or what the list had.
  String get _status => (_outcome != null && _outcome!.settled) ? _outcome!.status : entry.status;
  bool get _stillPending => _outcome == null || !_outcome!.settled;

  /// A deposit that waits on the person (PayPal approval, a card page) can be closed by them. The wallet service asks the
  /// provider first and settles the deposit instead if the money was already paid.
  bool get _canCancel =>
      entry.kind == _Kind.deposit &&
      _stillPending &&
      (_outcome?.canCancel == true || entry.gateway == 'paypal' || entry.gateway == 'stripe');

  /// What to tell the person before they have pressed Reconcile, in words that fit the service.
  String get _waitingText {
    if (entry.kind == _Kind.withdrawal) {
      final name = _gatewayLabel(entry.gateway);
      final who = name.isEmpty ? 'the payment service' : name;
      return 'Your wallet is only charged once $who confirms the money was sent, so nothing has been taken from it yet. '
          'Press Reconcile to ask $who now. It is settled as soon as $who gives a clear answer.';
    }
    switch (entry.gateway) {
      case 'paypal':
        return 'This PayPal payment was started but has not been confirmed. If you did not approve it on PayPal, no '
            'money has been taken. Press Reconcile to check with PayPal. You can then finish it or cancel it, and it '
            'closes by itself if it is left too long.';
      case 'stripe':
        return 'This card payment was started but has not been confirmed. If the card page was closed, no money has '
            'been taken. Press Reconcile to check with Stripe, or cancel it.';
      case 'mpesa':
        return 'The M-Pesa prompt has not been answered yet. Press Reconcile to ask Safaricom. If you entered your PIN '
            'the payment is credited, and if you cancelled the prompt it is closed.';
      case 'flutterwave':
        return 'This mobile money charge has not been confirmed yet. Approve the prompt on your phone if it is still '
            'there, then press Reconcile to ask Flutterwave. If it was never approved, it is closed after a day.';
      case 'nowpayments':
        return 'No confirmed crypto has arrived for this deposit yet. Press Reconcile to ask NOWPayments. A payment '
            'that is still confirming on the blockchain is credited when it finishes.';
      default:
        return 'This is still waiting for the payment service to confirm it. Press Reconcile to ask the service now, '
            'and the status is corrected if it has already finished or failed.';
    }
  }

  Future<void> _finish(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      Helpers.showToast('Could not open the payment page', isError: true);
    }
  }

  Future<void> _cancel() async {
    final label = _gatewayLabel(entry.gateway);
    final confirmed = await confirmRemoval(
      context,
      title: 'Cancel this deposit?',
      message: 'Nothing has been taken from your ${label.isEmpty ? 'account' : label}. After you cancel, this payment '
          'cannot be finished, and you can start a new deposit at any time. If the money was already paid, it is '
          'credited instead of cancelled.',
      action: 'Cancel deposit',
    );
    if (!confirmed || !mounted) return;
    setState(() => _checking = true);
    final outcome = await ref.read(walletProvider.notifier).cancelDeposit(entry.id);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _outcome = outcome;
    });
  }

  Future<void> _reconcile() async {
    setState(() => _checking = true);
    final outcome = await ref.read(walletProvider.notifier).reconcile(entry.reconcileKind, entry.id);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final gateway = _gatewayLabel(entry.gateway);
    final lines = <(String, String, bool)>[
      ('Type', entry.kindLabel, false),
      if (gateway.isNotEmpty) ('Service', gateway, false),
      ('Date', formatWhen(entry.when), false),
      if (entry.destination != null) ('Destination', entry.destination!, true),
      if (entry.note != null) ('Note', entry.note!, false),
      for (final item in entry.extra) (item.$1, item.$2, item.$1 == 'Crypto address'),
      if (entry.reference != null) ('Reference', entry.reference!, true),
      if (entry.providerReference != null) ('Service reference', entry.providerReference!, true),
      if (entry.id.isNotEmpty) ('Record id', entry.id, true),
    ];
    return Dialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p.radius + 4)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: tint(entry.positive ? p.success : p.primary, 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(entry.icon, size: 20, color: entry.positive ? p.success : p.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      entry.title,
                      style: TextStyle(color: p.textStrong, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: p.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      '${entry.positive ? '+' : '-'} ${formatMoney(entry.amount, entry.currency)}',
                      style: TextStyle(
                        color: entry.positive ? p.success : p.textStrong,
                        fontFamily: p.displayFont,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  StatusChip(status: _status),
                ],
              ),
              if (entry.otherPersonId != null && entry.otherPersonId!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${entry.otherPersonLabel ?? 'With'}  ',
                        style: TextStyle(color: p.textMuted, fontSize: 12.5),
                      ),
                      Expanded(
                        child: UserChip(
                          userId: entry.otherPersonId!,
                          subtitle: entry.otherPersonEmail,
                          radius: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (entry.failureReason != null && _outcome?.status != 'SUCCESS') ...[
                const SizedBox(height: 14),
                InfoBanner(message: entry.failureReason!, icon: Icons.error_outline, tone: p.danger),
              ] else if (entry.bucket == 'pending' && _stillPending) ...[
                const SizedBox(height: 14),
                InfoBanner(message: _waitingText, icon: Icons.hourglass_empty),
              ],
              if (_outcome != null) ...[
                const SizedBox(height: 12),
                InfoBanner(
                  message: _outcome!.message,
                  icon: _outcome!.status == 'SUCCESS'
                      ? Icons.check_circle_outline
                      : (_outcome!.status == 'FAILED' ? Icons.error_outline : Icons.info_outline),
                  tone: _outcome!.status == 'SUCCESS'
                      ? p.success
                      : (_outcome!.status == 'FAILED' ? p.danger : p.warning),
                ),
              ],
              if (entry.canReconcile && _stillPending) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: compactButton(context),
                      onPressed: _checking ? null : _reconcile,
                      icon: _checking
                          ? SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                          : const Icon(Icons.sync, size: 16),
                      label: Text(_checking ? 'Checking with ${_gatewayLabel(entry.gateway).isEmpty ? 'the service' : _gatewayLabel(entry.gateway)}' : 'Reconcile'),
                    ),
                    if (_outcome?.actionUrl != null)
                      OutlinedButton.icon(
                        onPressed: _checking ? null : () => _finish(_outcome!.actionUrl!),
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: Text('Finish on ${_gatewayLabel(entry.gateway).isEmpty ? 'the service' : _gatewayLabel(entry.gateway)}'),
                      ),
                    if (_canCancel)
                      TextButton.icon(
                        onPressed: _checking ? null : _cancel,
                        icon: Icon(Icons.close, size: 16, color: p.danger),
                        label: Text('Cancel deposit', style: TextStyle(color: p.danger)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              for (final line in lines) _DetailLine(label: line.$1, value: line.$2, copyable: line.$3),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value, required this.copyable});

  final String label;
  final String value;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: tint(p.outline, 0.7)))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
          ),
          Expanded(
            child: SelectableText(value, style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          if (copyable)
            InkWell(
              borderRadius: BorderRadius.circular(4),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: value));
                Helpers.showToast('$label copied');
              },
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(Icons.copy, size: 14, color: p.textMuted),
              ),
            ),
        ],
      ),
    );
  }
}
