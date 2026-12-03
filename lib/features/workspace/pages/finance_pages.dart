import 'package:flutter/material.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/glass_card.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/widgets/async_page.dart';
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Map<String, double> _numbers(dynamic value) {
  if (value is! Map) return const {};
  return value.map((k, v) => MapEntry(k.toString(), asDouble(v)));
}

String _tail(dynamic id) => id == null ? '' : '...${shortId(id)}';

const List<Choice> _depositStatuses = [
  Choice('PENDING', 'Pending'),
  Choice('SUCCESS', 'Success'),
  Choice('FAILED', 'Failed'),
];

const List<Choice> _providers = [
  Choice('MPESA', 'M-Pesa'),
  Choice('STRIPE', 'Stripe'),
  Choice('PAYPAL', 'PayPal'),
  Choice('FLUTTERWAVE', 'Flutterwave'),
  Choice('NOWPAYMENTS', 'NOWPayments'),
];

// ----------------------------------------------------------------- summary

class FinanceSummaryPage extends StatelessWidget {
  const FinanceSummaryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Money overview',
      subtitle: 'Wallet balances, volumes and the platform commission.',
      load: (ref) async {
        final today = _isoDate(DateTime.now());
        final results = await Future.wait<dynamic>([
          tryRequest(ref, walletDioProvider, '/admin/finance/reports/summary'),
          tryRequest(ref, walletDioProvider, '/admin/finance/reports/balance-overview',
              query: {'topN': 5}),
          tryRequest(ref, walletDioProvider, '/admin/finance/reports/daily',
              query: {'date': today}),
          tryRequest(ref, walletDioProvider, '/admin/gateway-balances/saved'),
        ]);
        return {
          'summary': results[0],
          'overview': results[1],
          'daily': results[2],
          'gateways': results[3],
        };
      },
      builder: (context, data) {
        final p = context.palette;
        final summary = data['summary'] == null ? null : asJson(data['summary']);
        final overview = data['overview'] == null ? null : asJson(data['overview']);
        final daily = data['daily'] == null ? null : asJson(data['daily']);
        final gateways =
            data['gateways'] == null ? <Json>[] : extractItems(data['gateways']);

        if (summary == null && overview == null && daily == null) {
          return const EmptyPane(
            title: 'The wallet service did not answer',
            message: 'Check that wallet-service is running on its port and that your role may read finance reports.',
            icon: Icons.cloud_off_outlined,
          );
        }

        final top = overview?['topWalletsByBalance'];
        final topList = top is List
            ? top.whereType<Map>().map((e) => Json.from(e)).toList()
            : <Json>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (summary != null)
              AdaptiveGrid(
                minTileWidth: 230,
                children: [
                  StatTile(
                    label: 'Platform balance',
                    value: money(summary['totalPlatformBalance']),
                    caption: '${asInt(summary['activeWalletCount'])} active wallets',
                    icon: Icons.account_balance_outlined,
                  ),
                  StatTile(
                    label: 'Deposits',
                    value: money(summary['totalDepositVolume']),
                    caption: '${asInt(summary['totalDepositCount'])} deposits',
                    icon: Icons.south_west,
                    tone: p.success,
                  ),
                  StatTile(
                    label: 'Payouts',
                    value: money(summary['totalDisbursementVolume']),
                    caption: '${asInt(summary['totalDisbursementCount'])} payouts',
                    icon: Icons.north_east,
                    tone: p.secondary,
                  ),
                  StatTile(
                    label: 'Transfers',
                    value: money(summary['totalTransferVolume']),
                    caption: '${asInt(summary['totalTransferCount'])} transfers',
                    icon: Icons.swap_horiz,
                    tone: p.tertiary,
                  ),
                  StatTile(
                    label: 'Payments',
                    value: money(summary['totalPaymentVolume']),
                    caption: '${asInt(summary['totalPaymentCount'])} payments',
                    icon: Icons.receipt_long_outlined,
                  ),
                  StatTile(
                    label: 'Commission earned',
                    value: money(summary['totalCommissionRevenue']),
                    icon: Icons.savings_outlined,
                    tone: p.success,
                  ),
                  StatTile(
                    label: 'Frozen wallets',
                    value: '${asInt(summary['frozenWalletCount'])}',
                    icon: Icons.ac_unit,
                    tone: p.danger,
                  ),
                  StatTile(
                    label: 'Total wallets',
                    value: '${asInt(summary['totalWalletCount'])}',
                    icon: Icons.wallet_outlined,
                  ),
                ],
              ),
            if (summary != null &&
                _numbers(summary['depositVolumeByProvider']).isNotEmpty)
              _bars(context, 'Deposit volume by gateway',
                  _numbers(summary['depositVolumeByProvider']), money: true),
            if (summary != null &&
                _numbers(summary['disbursementVolumeByProvider']).isNotEmpty)
              _bars(context, 'Payout volume by gateway',
                  _numbers(summary['disbursementVolumeByProvider']), money: true),
            if (daily != null) ...[
              SectionLabel("Today (${daily['date'] ?? _isoDate(DateTime.now())})"),
              AdaptiveGrid(
                minTileWidth: 210,
                children: [
                  StatTile(
                    label: 'Deposited today',
                    value: money(daily['totalDepositAmount']),
                    caption: '${asInt(daily['depositCount'])} deposits',
                    icon: Icons.south_west,
                    tone: p.success,
                  ),
                  StatTile(
                    label: 'Paid out today',
                    value: money(daily['totalDisbursementAmount']),
                    caption: '${asInt(daily['disbursementCount'])} payouts',
                    icon: Icons.north_east,
                    tone: p.secondary,
                  ),
                  StatTile(
                    label: 'Commission today',
                    value: money(daily['totalCommissionRevenue']),
                    icon: Icons.savings_outlined,
                    tone: p.success,
                  ),
                ],
              ),
            ],
            if (topList.isNotEmpty) ...[
              const SectionLabel('Largest wallets'),
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    for (final row in topList)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.wallet_outlined, color: p.primary),
                        title: Text(
                          (row['accountNumber'] ?? row['userId'] ?? 'Wallet').toString(),
                          style: TextStyle(
                            color: p.textStrong,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: Text(
                          money(row['balance']),
                          style: TextStyle(
                            color: p.textStrong,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (gateways.isNotEmpty) ...[
              const SectionLabel('Last known gateway balances'),
              AdaptiveGrid(
                minTileWidth: 260,
                children: [
                  for (final row in gateways)
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  (row['provider'] ?? '').toString(),
                                  style: TextStyle(
                                    color: p.textStrong,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if ((row['status'] ?? '').toString().isNotEmpty)
                                StatusBadge(status: row['status'].toString()),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _balanceText(row['balances']),
                            style: TextStyle(color: p.textStrong, height: 1.4),
                          ),
                          if (row['lastUpdated'] != null)
                            Text(
                              'Updated ${displayValue(row['lastUpdated'])}',
                              style: TextStyle(color: p.textMuted, fontSize: 11.5),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _bars(BuildContext context, String title, Map<String, double> values,
      {bool money = false}) {
    final maxValue = values.values.fold<double>(0, (a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(title),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (final entry in values.entries)
                BarRow(
                  label: prettyEnum(entry.key),
                  value: entry.value,
                  maxValue: maxValue,
                  trailing: money ? _short(entry.value) : null,
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _short(double value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
    return value.toStringAsFixed(0);
  }
}

String _balanceText(dynamic balances) {
  if (balances is! List || balances.isEmpty) return 'No balance on record';
  final lines = <String>[];
  for (final entry in balances) {
    if (entry is! Map) continue;
    final amounts = entry['amounts'];
    final amountText = amounts is Map
        ? amounts.entries.map((e) => '${e.key} ${displayValue(e.value)}').join(', ')
        : '';
    lines.add('${entry['currency'] ?? ''}: $amountText');
  }
  return lines.isEmpty ? 'No balance on record' : lines.join('\n');
}

// -------------------------------------------------------------------- lists

class FinanceDepositsPage extends StatelessWidget {
  const FinanceDepositsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Deposits',
      subtitle: 'Money coming into wallets from every gateway.',
      client: walletDioProvider,
      path: '/admin/finance/deposits',
      query: const {'sort': 'createdAt,desc'},
      filters: const [
        FilterSpec(name: 'status', label: 'Status', options: _depositStatuses),
        FilterSpec(name: 'provider', label: 'Gateway', options: _providers),
        FilterSpec(name: 'userId', label: 'User id'),
        FilterSpec(name: 'fromDate', label: 'From (YYYY-MM-DD)'),
        FilterSpec(name: 'toDate', label: 'To (YYYY-MM-DD)'),
      ],
      record: RecordSpec(
        icon: Icons.south_west,
        title: (row) => money(row['amount'], (row['currency'] ?? 'KES').toString()),
        subtitle: (row) =>
            '${row['provider'] ?? ''} ${row['channel'] ?? ''}  -  ${displayValue(row['createdAt'])}',
        badgeKeys: const ['status'],
        fields: [
          FieldSpec('User', (row) => _tail(row['userId'])),
          FieldSpec.key('Reference', 'reference'),
          FieldSpec.key('Gateway reference', 'providerReference'),
          FieldSpec.key('Why it failed', 'failureReason'),
        ],
      ),
    );
  }
}

class FinanceDisbursementsPage extends StatelessWidget {
  const FinanceDisbursementsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Payouts',
      subtitle: 'Money leaving wallets to phones, cards and accounts.',
      client: walletDioProvider,
      path: '/admin/finance/disbursements',
      query: const {'sort': 'createdAt,desc'},
      filters: const [
        FilterSpec(
          name: 'status',
          label: 'Status',
          options: [
            Choice('PENDING', 'Pending'),
            Choice('SUCCESS', 'Success'),
            Choice('FAILED', 'Failed'),
          ],
        ),
        FilterSpec(name: 'provider', label: 'Gateway', options: _providers),
        FilterSpec(name: 'userId', label: 'User id'),
        FilterSpec(name: 'fromDate', label: 'From (YYYY-MM-DD)'),
        FilterSpec(name: 'toDate', label: 'To (YYYY-MM-DD)'),
      ],
      record: RecordSpec(
        icon: Icons.north_east,
        title: (row) => money(row['amount'], (row['currency'] ?? 'KES').toString()),
        subtitle: (row) =>
            '${row['provider'] ?? ''} to ${row['destination'] ?? ''}  -  ${displayValue(row['createdAt'])}',
        badgeKeys: const ['status'],
        fields: [
          FieldSpec('User', (row) => _tail(row['userId'])),
          FieldSpec('Debited', (row) => row['totalDebited'] == null
              ? ''
              : money(row['totalDebited'], (row['currency'] ?? 'KES').toString())),
          FieldSpec('Commission rate', (row) => row['commissionRate'] == null
              ? ''
              : '${(asDouble(row['commissionRate']) * 100).toStringAsFixed(1)}%'),
          FieldSpec.key('Reference', 'reference'),
          FieldSpec.key('Why it failed', 'failureReason'),
        ],
      ),
    );
  }
}

class FinanceTransfersPage extends StatelessWidget {
  const FinanceTransfersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Transfers',
      subtitle: 'Wallet to wallet movements between people.',
      client: walletDioProvider,
      path: '/admin/finance/transfers',
      query: const {'sort': 'createdAt,desc'},
      record: RecordSpec(
        icon: Icons.swap_horiz,
        title: (row) => money(row['amount'], (row['currency'] ?? 'KES').toString()),
        subtitle: (row) =>
            '${row['senderEmail'] ?? _tail(row['senderId'])} to ${row['recipientEmail'] ?? _tail(row['recipientId'])}',
        badgeKeys: const ['status'],
        fields: [
          FieldSpec.key('When', 'createdAt'),
          FieldSpec('Total debited', (row) => row['totalDebited'] == null
              ? ''
              : money(row['totalDebited'], (row['currency'] ?? 'KES').toString())),
          FieldSpec.key('Note', 'description'),
          FieldSpec.key('Reference', 'reference'),
          FieldSpec.key('Why it failed', 'failureReason'),
        ],
      ),
    );
  }
}

class FinancePaymentsPage extends StatelessWidget {
  const FinancePaymentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Payments',
      subtitle: 'Wallet payments for platform services.',
      client: walletDioProvider,
      path: '/admin/finance/payments',
      query: const {'sort': 'createdAt,desc'},
      record: RecordSpec(
        icon: Icons.receipt_long_outlined,
        title: (row) => money(row['amount'], (row['currency'] ?? 'KES').toString()),
        subtitle: (row) =>
            '${row['service'] ?? ''}  -  ${displayValue(row['createdAt'])}',
        badgeKeys: const ['status'],
        fields: [
          FieldSpec.key('Payer', 'email'),
          FieldSpec.key('Note', 'description'),
          FieldSpec.key('Started by', 'initiatedBy'),
          FieldSpec.key('Reference', 'reference'),
          FieldSpec.key('Why it failed', 'failureReason'),
        ],
      ),
    );
  }
}

class FinanceLedgerPage extends StatelessWidget {
  const FinanceLedgerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Company ledger',
      subtitle: 'Every commission and revenue entry the platform recorded.',
      client: walletDioProvider,
      path: '/admin/finance/ledger',
      query: const {'sort': 'createdAt,desc'},
      filters: const [
        FilterSpec(name: 'type', label: 'Type'),
        FilterSpec(name: 'userId', label: 'User id'),
        FilterSpec(name: 'fromDate', label: 'From (YYYY-MM-DD)'),
        FilterSpec(name: 'toDate', label: 'To (YYYY-MM-DD)'),
      ],
      record: RecordSpec(
        icon: Icons.menu_book_outlined,
        title: (row) => money(row['amount'], (row['currency'] ?? 'KES').toString()),
        subtitle: (row) =>
            '${prettyEnum((row['type'] ?? '').toString())}  -  ${displayValue(row['createdAt'])}',
        fields: [
          FieldSpec.key('What', 'description'),
          FieldSpec('Gross', (row) => row['grossAmount'] == null
              ? ''
              : money(row['grossAmount'], (row['currency'] ?? 'KES').toString())),
          FieldSpec('Rate', (row) => row['rateApplied'] == null
              ? ''
              : '${(asDouble(row['rateApplied']) * 100).toStringAsFixed(2)}%'),
          FieldSpec('User', (row) => _tail(row['userId'])),
          FieldSpec.key('Source', 'sourceReference'),
        ],
      ),
    );
  }
}

class FinanceWalletsPage extends StatelessWidget {
  const FinanceWalletsPage({super.key, this.canAdjust = false});

  /// Freeze and manual credit or debit are for admin and operations.
  final bool canAdjust;

  @override
  Widget build(BuildContext context) {
    const adjustFields = [
      PromptField(
        name: 'amount',
        label: 'Amount',
        kind: PromptKind.number,
        inBody: true,
      ),
      PromptField(
        name: 'reason',
        label: 'Reason (kept in the audit trail)',
        kind: PromptKind.multiline,
        inBody: true,
      ),
    ];
    return ResourceListView(
      title: 'Wallets',
      subtitle: 'Every wallet on the platform.',
      client: walletDioProvider,
      path: '/admin/wallet/wallets',
      record: RecordSpec(
        icon: Icons.wallet_outlined,
        title: (row) => (row['accountNumber'] ?? 'Wallet').toString(),
        subtitle: (row) => 'User ${_tail(row['userId'])}',
        fields: [
          FieldSpec('Balance', (row) =>
              money(row['balance'], (row['currency'] ?? 'KES').toString())),
          FieldSpec('State', (row) => (row['isFrozen'] == true || row['frozen'] == true)
              ? 'Frozen'
              : 'Active'),
          FieldSpec.key('M-Pesa', 'mpesaPhoneNumber'),
          FieldSpec.key('PayPal', 'paypalConnectedEmail'),
          FieldSpec('Card', (row) => row['hasSavedCard'] == true
              ? (row['cardBrand'] ?? 'Saved card').toString()
              : ''),
        ],
      ),
      actions: canAdjust
          ? [
              RowAction(
                label: 'Freeze',
                icon: Icons.ac_unit,
                method: 'PUT',
                danger: true,
                path: (row) => '/admin/wallet/wallets/${row['userId']}/freeze',
                confirm: 'Freeze this wallet? Money cannot move until it is unfrozen.',
                visible: (row) => !(row['isFrozen'] == true || row['frozen'] == true),
                successMessage: 'Wallet frozen',
              ),
              RowAction(
                label: 'Unfreeze',
                icon: Icons.lock_open_outlined,
                method: 'PUT',
                path: (row) => '/admin/wallet/wallets/${row['userId']}/unfreeze',
                visible: (row) => row['isFrozen'] == true || row['frozen'] == true,
                successMessage: 'Wallet unfrozen',
              ),
              RowAction(
                label: 'Credit',
                icon: Icons.add_circle_outline,
                method: 'POST',
                path: (row) => '/admin/wallet/wallets/${row['userId']}/credit',
                fields: adjustFields,
                successMessage: 'Wallet credited',
              ),
              RowAction(
                label: 'Debit',
                icon: Icons.remove_circle_outline,
                method: 'POST',
                danger: true,
                path: (row) => '/admin/wallet/wallets/${row['userId']}/debit',
                fields: adjustFields,
                successMessage: 'Wallet debited',
              ),
            ]
          : const [],
    );
  }
}

class GatewayBalancesPage extends StatelessWidget {
  const GatewayBalancesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Gateway balances',
      subtitle: 'Live balance at each payment provider. M-Pesa answers a moment later.',
      load: (ref) async {
        final body = await sendRequest(
          ref.read(walletDioProvider),
          'GET',
          '/admin/gateway-balances',
        );
        return {'rows': extractItems(body)};
      },
      builder: (context, data) {
        final p = context.palette;
        final rows = data['rows'] as List<Json>;
        if (rows.isEmpty) {
          return const EmptyPane(title: 'No gateway answered');
        }
        return AdaptiveGrid(
          minTileWidth: 280,
          children: [
            for (final row in rows)
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (row['provider'] ?? '').toString(),
                            style: TextStyle(
                              color: p.textStrong,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if ((row['status'] ?? '').toString().isNotEmpty)
                          StatusBadge(status: row['status'].toString()),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _balanceText(row['balances']),
                      style: TextStyle(color: p.textStrong, height: 1.45),
                    ),
                    if ((row['message'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        row['message'].toString(),
                        style: TextStyle(color: p.textMuted, fontSize: 12.5),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class ReconciliationPage extends StatelessWidget {
  const ReconciliationPage({super.key});

  static bool _code(Json row, String code) => row['actionCode'] == code;

  @override
  Widget build(BuildContext context) {
    const rejectField = PromptField(name: 'reason', label: 'Reason');
    return ResourceListView(
      title: 'Needs a decision',
      subtitle: 'Deposits, payouts and M-Pesa operations stuck waiting for a person.',
      client: walletDioProvider,
      path: '/admin/reconciliation/pending',
      paged: false,
      emptyTitle: 'All clear',
      emptyMessage: 'Nothing is waiting for review.',
      record: RecordSpec(
        icon: Icons.rule_folder_outlined,
        title: (row) =>
            '${row['displaySummary'] ?? 'Item'}${row['amount'] == null ? '' : '  -  ${money(row['amount'])}'}',
        subtitle: (row) =>
            '${row['provider'] ?? ''}  -  pending ${asInt(row['minutesPending'])} min',
        fields: [
          FieldSpec.key('What to do', 'resolutionMessage'),
          FieldSpec('User', (row) => _tail(row['userId'])),
          FieldSpec.key('Reference', 'reference'),
          FieldSpec.key('Since', 'createdAt'),
        ],
      ),
      actions: [
        RowAction(
          label: 'Approve deposit',
          icon: Icons.check_circle_outline,
          method: 'POST',
          path: (row) => '/admin/reconciliation/deposits/${row['id']}/approve',
          confirm: 'Credit this deposit to the wallet?',
          visible: (row) => _code(row, 'APPROVE_REJECT_DEPOSIT'),
          successMessage: 'Deposit approved',
        ),
        RowAction(
          label: 'Reject deposit',
          icon: Icons.cancel_outlined,
          method: 'POST',
          danger: true,
          path: (row) => '/admin/reconciliation/deposits/${row['id']}/reject',
          fields: const [rejectField],
          visible: (row) => _code(row, 'APPROVE_REJECT_DEPOSIT'),
          successMessage: 'Deposit rejected',
        ),
        RowAction(
          label: 'Approve payout',
          icon: Icons.check_circle_outline,
          method: 'POST',
          path: (row) => '/admin/reconciliation/disbursements/${row['id']}/approve',
          confirm: 'Mark this payout as paid?',
          visible: (row) => _code(row, 'APPROVE_REJECT_DISBURSEMENT'),
          successMessage: 'Payout approved',
        ),
        RowAction(
          label: 'Reject payout',
          icon: Icons.cancel_outlined,
          method: 'POST',
          danger: true,
          path: (row) => '/admin/reconciliation/disbursements/${row['id']}/reject',
          fields: const [rejectField],
          visible: (row) => _code(row, 'APPROVE_REJECT_DISBURSEMENT'),
          successMessage: 'Payout rejected',
        ),
        RowAction(
          label: 'Approve reversal',
          icon: Icons.undo,
          method: 'POST',
          path: (row) => '/admin/reconciliation/mpesa-operations/${row['id']}/approve-reversal',
          confirm: 'Approve this M-Pesa reversal?',
          visible: (row) => _code(row, 'APPROVE_REJECT_REVERSAL'),
          successMessage: 'Reversal approved',
        ),
        RowAction(
          label: 'Reject reversal',
          icon: Icons.cancel_outlined,
          method: 'POST',
          danger: true,
          path: (row) => '/admin/reconciliation/mpesa-operations/${row['id']}/reject-reversal',
          fields: const [rejectField],
          visible: (row) => _code(row, 'APPROVE_REJECT_REVERSAL'),
          successMessage: 'Reversal rejected',
        ),
        RowAction(
          label: 'Close',
          icon: Icons.done_all,
          method: 'POST',
          path: (row) => '/admin/reconciliation/mpesa-operations/${row['id']}/close',
          fields: const [
            PromptField(name: 'note', label: 'Note (optional)', required: false),
          ],
          visible: (row) => _code(row, 'CLOSE_OPERATION'),
          successMessage: 'Closed',
        ),
      ],
    );
  }
}
