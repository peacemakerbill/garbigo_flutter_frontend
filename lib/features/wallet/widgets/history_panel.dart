import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

enum _HistoryView { all, deposits, transfers }

class HistoryPanel extends ConsumerStatefulWidget {
  const HistoryPanel({super.key});

  @override
  ConsumerState<HistoryPanel> createState() => _HistoryPanelState();
}

class _HistoryPanelState extends ConsumerState<HistoryPanel> {
  _HistoryView _view = _HistoryView.all;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(walletProvider);

    final rows = <_Row>[];
    if (_view != _HistoryView.transfers) {
      for (final item in state.deposits) {
        rows.add(_Row(
          icon: Icons.south_west,
          title: 'Deposit via ${item.provider}',
          subtitle: item.failureReason ?? formatWhen(item.createdAt),
          amount: formatMoney(item.amount, item.currency),
          status: item.status,
          positive: true,
          when: item.createdAt,
        ));
      }
    }
    if (_view != _HistoryView.deposits) {
      for (final item in state.transfers) {
        final sent = item.isSent;
        rows.add(_Row(
          icon: sent ? Icons.north_east : Icons.south_west,
          title: sent
              ? 'Sent to ${item.recipientEmail ?? 'recipient'}'
              : 'Received from ${item.senderEmail ?? 'sender'}',
          subtitle: item.failureReason ?? formatWhen(item.createdAt),
          amount: formatMoney(item.amount, item.currency),
          status: item.status,
          positive: !sent,
          when: item.createdAt,
        ));
      }
    }
    if (_view == _HistoryView.all) {
      for (final item in state.transactions) {
        if (item.type == 'DEPOSIT' || item.type == 'TRANSFER') continue;
        rows.add(_Row(
          icon: Icons.receipt_long_outlined,
          title: _titleFor(item),
          subtitle: item.description ?? formatWhen(item.createdAt),
          amount: formatMoney(item.amount, item.currency),
          status: item.status,
          positive: item.type == 'REFUND',
          when: item.createdAt,
        ));
      }
    }
    rows.sort((a, b) {
      final left = a.when ?? DateTime.fromMillisecondsSinceEpoch(0);
      final right = b.when ?? DateTime.fromMillisecondsSinceEpoch(0);
      return right.compareTo(left);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: PanelTitle(
                title: 'Activity',
                subtitle: 'Everything that moved through your wallet',
              ),
            ),
            IconButton(
              tooltip: 'Reload',
              onPressed: state.historyLoading
                  ? null
                  : () => ref.read(walletProvider.notifier).loadHistory(),
              icon: Icon(Icons.refresh, color: p.primary),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: [
            for (final option in _HistoryView.values)
              ChoiceChip(
                label: Text(_labelFor(option)),
                selected: _view == option,
                onSelected: (_) => setState(() => _view = option),
                selectedColor: tint(p.primary, 0.22),
                labelStyle: TextStyle(
                  color: _view == option ? p.primary : p.textStrong,
                  fontWeight: FontWeight.w700,
                ),
                side: BorderSide(color: _view == option ? p.primary : p.outline),
                backgroundColor: tint(p.surface, 0.6),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (state.historyLoading && rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator(color: p.primary)),
          )
        else if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                Icon(Icons.inbox_outlined, size: 44, color: p.textMuted),
                const SizedBox(height: 10),
                Text('Nothing here yet', style: TextStyle(color: p.textMuted)),
              ],
            ),
          )
        else
          for (final row in rows) _HistoryTile(row: row),
      ],
    );
  }

  String _labelFor(_HistoryView view) {
    switch (view) {
      case _HistoryView.all:
        return 'All';
      case _HistoryView.deposits:
        return 'Deposits';
      case _HistoryView.transfers:
        return 'Transfers';
    }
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
}

class _Row {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.status,
    required this.positive,
    required this.when,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String amount;
  final String status;
  final bool positive;
  final DateTime? when;
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.row});

  final _Row row;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = row.positive ? p.success : p.textStrong;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint(p.surface, 0.6),
        borderRadius: BorderRadius.circular(p.radius * 0.8),
        border: Border.all(color: tint(p.outline, 0.8)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tint(row.positive ? p.success : p.primary, 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(row.icon, size: 20, color: row.positive ? p.success : p.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  row.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${row.positive ? '+' : '-'} ${row.amount}',
                style: TextStyle(color: tone, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              StatusChip(status: row.status),
            ],
          ),
        ],
      ),
    );
  }
}
