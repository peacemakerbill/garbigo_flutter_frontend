import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/admin/admin_charts.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_links.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/async_page.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Everything about money that needs a decision in one place: payouts and deposits waiting for review, jobs a client
/// disputes, payments that failed and complaints nobody has picked up.
class MoneyDisputesPage extends StatelessWidget {
  const MoneyDisputesPage({super.key, required this.shell});

  final ShellController shell;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Finance and disputes',
      subtitle: 'What is waiting for a decision, and how money is moving.',
      load: (ref) async {
        final results = await Future.wait<dynamic>([
          getJson(ref, collectionDioProvider, '/admin/analytics/overview', query: {'days': 30}),
          getJson(ref, walletDioProvider, '/admin/finance/reports/summary'),
          tryRequest(ref, walletDioProvider, '/admin/reconciliation/pending'),
          tryRequest(ref, collectionDioProvider, '/admin/collections', query: {'status': 'DISPUTED', 'size': 8}),
          tryRequest(ref, collectionDioProvider, '/admin/sewage-requests', query: {'status': 'DISPUTED', 'size': 8}),
          tryRequest(ref, collectionDioProvider, '/admin/collections', query: {'paymentStatus': 'FAILED', 'size': 8}),
          tryRequest(ref, collectionDioProvider, '/admin/sewage-requests', query: {'paymentStatus': 'FAILED', 'size': 8}),
          tryRequest(ref, collectionDioProvider, '/admin/complaints', query: {'status': 'OPEN', 'size': 6}),
        ]);
        return <String, dynamic>{
          'analytics': results[0],
          'wallet': results[1],
          'pending': results[2],
          'disputedPickups': results[3],
          'disputedSeptic': results[4],
          'failedPickups': results[5],
          'failedSeptic': results[6],
          'complaints': results[7],
        };
      },
      builder: (context, data) {
        final analytics = data['analytics'] == null ? null : obj(data['analytics']);
        final wallet = data['wallet'] == null ? null : obj(data['wallet']);
        final pending = data['pending'] == null ? <Json>[] : extractItems(data['pending']);
        final disputed = _merge(data['disputedPickups'], data['disputedSeptic']);
        final failed = _merge(data['failedPickups'], data['failedSeptic']);
        final complaints = data['complaints'] == null ? <Json>[] : extractItems(data['complaints']);

        if (analytics == null && wallet == null && data['pending'] == null) {
          return const EmptyPane(
            title: 'No service answered',
            message: 'Check that the collection and wallet services are running and that your role may read finance reports.',
            icon: Icons.cloud_off_outlined,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tiles(context, analytics, wallet, pending.length),
            const SizedBox(height: 14),
            _pendingPanel(context, pending),
            const SizedBox(height: 14),
            PanelRow(children: [
              _jobsPanel(
                context,
                title: 'Disputed jobs',
                subtitle: 'A client says the job was not done',
                rows: disputed,
                empty: 'No disputed jobs.',
                reason: 'disputeReason',
                target: AdminLinks.pickups,
              ),
              _jobsPanel(
                context,
                title: 'Failed payments',
                subtitle: 'The wallet could not take the money',
                rows: failed,
                empty: 'No failed payments.',
                reason: null,
                target: AdminLinks.pickups,
              ),
            ]),
            const SizedBox(height: 14),
            _complaintsPanel(context, complaints),
          ],
        );
      },
    );
  }

  static List<Json> _merge(dynamic pickups, dynamic septic) {
    final rows = <Json>[
      if (pickups != null) ...extractItems(pickups).map((r) => {...r, '_type': 'Pickup'}),
      if (septic != null) ...extractItems(septic).map((r) => {...r, '_type': 'Septic service'}),
    ];
    rows.sort((a, b) => text(b['updatedAt']).compareTo(text(a['updatedAt'])));
    return rows;
  }

  Widget _tiles(BuildContext context, Json? analytics, Json? wallet, int pending) {
    final p = context.palette;
    int attention(String key) {
      if (analytics == null) return 0;
      for (final item in objs(analytics['attention'])) {
        if (text(item['key']) == key) return asInt(item['count']);
      }
      return 0;
    }

    final disputes = attention('disputes');
    final payments = attention('payments');
    final totals = analytics == null ? <String, dynamic>{} : obj(analytics['totals']);
    final before = analytics == null ? <String, dynamic>{} : obj(analytics['previous']);
    return AdaptiveGrid(
      minTileWidth: 225,
      children: [
        KpiCard(
          label: 'Waiting for a decision',
          value: '$pending',
          icon: Icons.rule_folder_outlined,
          tone: pending > 0 ? p.warning : p.success,
          caption: 'Deposits, payouts, M-Pesa',
          onTap: () => shell.goTo(AdminLinks.decisions),
        ),
        KpiCard(
          label: 'Disputed jobs',
          value: '$disputes',
          icon: Icons.report_gmailerrorred_outlined,
          tone: disputes > 0 ? p.danger : p.success,
          caption: analytics == null ? null : 'Dispute rate ${percentText(totals['disputeRate'] == null ? null : asDouble(totals['disputeRate']))}',
          footer: analytics == null
              ? null
              : DeltaBadge(
                  current: totals['disputeRate'] == null ? null : asDouble(totals['disputeRate']),
                  previous: before['disputeRate'] == null ? null : asDouble(before['disputeRate']),
                  points: true,
                  lowerIsBetter: true,
                ),
        ),
        KpiCard(
          label: 'Failed payments',
          value: '$payments',
          icon: Icons.credit_card_off_outlined,
          tone: payments > 0 ? p.danger : p.success,
        ),
        if (wallet != null) ...[
          KpiCard(
            label: 'Wallet balances',
            value: money(wallet['totalPlatformBalance']),
            icon: Icons.account_balance_outlined,
            caption: '${asInt(wallet['activeWalletCount'])} active, ${asInt(wallet['frozenWalletCount'])} frozen',
            onTap: () => shell.goTo(AdminLinks.wallets),
          ),
          KpiCard(
            label: 'Commission earned',
            value: money(wallet['totalCommissionRevenue']),
            icon: Icons.savings_outlined,
            tone: p.success,
          ),
          KpiCard(
            label: 'Payments volume',
            value: money(wallet['totalPaymentVolume']),
            icon: Icons.receipt_long_outlined,
            tone: p.secondary,
            caption: '${asInt(wallet['totalPaymentCount'])} payments',
          ),
        ],
      ],
    );
  }

  Widget _pendingPanel(BuildContext context, List<Json> pending) {
    final p = context.palette;
    return ChartPanel(
      title: 'Waiting for a decision',
      subtitle: 'The oldest first',
      trailing: TextButton(
        onPressed: () => shell.goTo(AdminLinks.decisions),
        child: const Text('Open all'),
      ),
      child: pending.isEmpty
          ? const AllClear('Nothing is waiting for review.')
          : Column(
              children: [
                for (final row in pending.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text(row['displaySummary']).isEmpty ? 'Item' : text(row['displaySummary']),
                                style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              Text(
                                [
                                  text(row['provider']),
                                  'pending ${minutesText(asInt(row['minutesPending']))}',
                                ].where((s) => s.isNotEmpty).join(', '),
                                style: TextStyle(color: p.textMuted, fontSize: 12),
                              ),
                              if (text(row['resolutionMessage']).isNotEmpty)
                                Text(text(row['resolutionMessage']), style: TextStyle(color: p.textMuted, fontSize: 12)),
                            ],
                          ),
                        ),
                        if (row['amount'] != null)
                          Text(money(row['amount']), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _jobsPanel(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<Json> rows,
    required String empty,
    required String? reason,
    required int target,
  }) {
    final p = context.palette;
    return ChartPanel(
      title: title,
      subtitle: subtitle,
      trailing: TextButton(onPressed: () => shell.goTo(target), child: const Text('Open pickups')),
      child: rows.isEmpty
          ? AllClear(empty)
          : Column(
              children: [
                for (final r in rows.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${text(r['_type'])}, ${displayValue(r['location'])}'.replaceAll(RegExp(r',\s*$'), ''),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              if (reason != null && text(r[reason]).isNotEmpty)
                                Text(text(r[reason]), style: TextStyle(color: p.textMuted, fontSize: 12)),
                              Text(
                                '${prettyEnum(text(r['paymentStatus']))}, updated ${ago(r['updatedAt'])}',
                                style: TextStyle(color: p.textMuted, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        if (r['quotedPrice'] != null)
                          Text(
                            money(r['quotedPrice'], text(r['currency']).isEmpty ? 'USD' : text(r['currency'])),
                            style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _complaintsPanel(BuildContext context, List<Json> rows) {
    final p = context.palette;
    return ChartPanel(
      title: 'Open complaints',
      subtitle: 'Not yet picked up by staff',
      trailing: TextButton(
        onPressed: () => shell.goTo(AdminLinks.complaints),
        child: const Text('Open all'),
      ),
      child: rows.isEmpty
          ? const AllClear('No open complaints.')
          : Column(
              children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Pill(prettyEnum(text(r['category'])), color: p.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            text(r['description']),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textStrong, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(ago(r['createdAt']), style: TextStyle(color: p.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
