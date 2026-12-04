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

/// The first screen an administrator sees: what needs a person, how the last 30 days went, who is out in the field
/// and how healthy the platform is. Every number comes from a live endpoint.
class CommandCentrePage extends StatelessWidget {
  const CommandCentrePage({super.key, required this.shell});

  final ShellController shell;

  static const int _days = 30;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Command centre',
      subtitle: 'The last $_days days, compared with the $_days before.',
      load: (ref) async {
        final results = await Future.wait<Json?>([
          getJson(ref, collectionDioProvider, '/admin/analytics/overview', query: {'days': _days}),
          getJson(ref, collectionDioProvider, '/admin/ops/live'),
          getJson(ref, usersDioProvider, '/users/admin/overview'),
          getJson(ref, usersDioProvider, '/collector-applications/stats'),
          getJson(ref, walletDioProvider, '/admin/finance/reports/summary'),
          getJson(ref, collectionDioProvider, '/admin/system/health'),
        ]);
        return <String, dynamic>{
          'analytics': results[0],
          'live': results[1],
          'users': results[2],
          'apps': results[3],
          'wallet': results[4],
          'health': results[5],
        };
      },
      builder: (context, data) {
        final analytics = data['analytics'] == null ? null : obj(data['analytics']);
        final live = data['live'] == null ? null : obj(data['live']);
        final users = data['users'] == null ? null : obj(data['users']);
        final apps = data['apps'] == null ? null : obj(data['apps']);
        final wallet = data['wallet'] == null ? null : obj(data['wallet']);
        final health = data['health'] == null ? null : obj(data['health']);

        if (analytics == null && live == null && users == null && wallet == null) {
          return const EmptyPane(
            title: 'No service answered',
            message: 'Check that the collection, auth and wallet services are running and that you are signed in as an administrator.',
            icon: Icons.cloud_off_outlined,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _attention(context, analytics, apps, health),
            const SizedBox(height: 16),
            if (analytics != null) ..._kpis(context, analytics, live, wallet),
            if (analytics != null) ...[
              const SizedBox(height: 14),
              _trend(context, analytics),
              const SizedBox(height: 14),
              PanelRow(children: [
                _statusPanel(context, analytics),
                _hoursPanel(context, analytics),
                _areasPanel(context, analytics),
                _wastePanel(context, analytics),
              ]),
            ],
            const SizedBox(height: 14),
            PanelRow(children: [
              if (users != null) _peoplePanel(context, users),
              if (users != null || apps != null) _queuePanel(context, users, apps),
              if (live != null) _fieldPanel(context, live),
              if (health != null) _healthPanel(context, health),
            ]),
          ],
        );
      },
    );
  }

  // attention

  Widget _attention(BuildContext context, Json? analytics, Json? apps, Json? health) {
    final rows = <Widget>[];
    final targets = <String, int>{
      'waiting': AdminLinks.live,
      'overdue': AdminLinks.live,
      'disputes': AdminLinks.money,
      'complaints': AdminLinks.complaints,
      'staleComplaints': AdminLinks.complaints,
      'payments': AdminLinks.money,
    };
    if (analytics != null) {
      for (final item in objs(analytics['attention'])) {
        final count = asInt(item['count']);
        if (count <= 0) continue;
        rows.add(AttentionRow(
          label: text(item['label']),
          hint: text(item['hint']),
          count: count,
          severity: text(item['severity']),
          onTap: () => shell.goTo(targets[text(item['key'])] ?? AdminLinks.commandCentre),
        ));
      }
    }
    final waiting = asInt(apps?['awaitingReview']);
    if (waiting > 0) {
      final oldest = apps?['oldestWaitingDays'];
      rows.add(AttentionRow(
        label: 'Collector applications to review',
        hint: oldest == null ? 'Waiting for a decision' : 'The oldest has waited ${asInt(oldest)} days',
        count: waiting,
        severity: asInt(oldest) >= 3 ? 'danger' : 'warning',
        onTap: () => shell.goTo(AdminLinks.applications),
      ));
    }
    if (health != null && text(health['overall']) == 'DEGRADED') {
      final down = objs(health['checks']).where((c) => text(c['status']) == 'DOWN').length;
      rows.add(AttentionRow(
        label: 'Parts of the platform are down',
        hint: 'Open system health to see which ones',
        count: down,
        severity: 'danger',
        onTap: () => shell.goTo(AdminLinks.system),
      ));
    }
    return ChartPanel(
      title: 'Needs a person',
      subtitle: rows.isEmpty ? 'Nothing is waiting' : 'Tap a line to go there',
      child: rows.isEmpty
          ? const AllClear('All clear. No late jobs, disputes, open complaints or applications are waiting.')
          : Column(children: rows),
    );
  }

  // KPIs

  List<Widget> _kpis(BuildContext context, Json a, Json? live, Json? wallet) {
    final p = context.palette;
    final totals = obj(a['totals']);
    final before = obj(a['previous']);
    final daily = objs(a['daily']);
    final currency = text(a['primaryCurrency']);
    final paid = numMap(a['paidByCurrency']);
    final paidBefore = numMap(a['previousPaidByCurrency']);
    final revenue = currency.isEmpty ? 0.0 : (paid[currency] ?? 0);
    final revenueBefore = currency.isEmpty ? 0.0 : (paidBefore[currency] ?? 0);
    final clients = obj(a['clients']);
    final ratings = obj(a['ratings']);
    final summary = live == null ? null : obj(live['summary']);
    final completion = totals['completionRate'] == null ? null : asDouble(totals['completionRate']);
    final completionBefore = before['completionRate'] == null ? null : asDouble(before['completionRate']);
    return [
      AdaptiveGrid(
        minTileWidth: 235,
        children: [
          KpiCard(
            label: 'Requests',
            value: compact(asInt(totals['created'])),
            icon: Icons.inventory_2_outlined,
            spark: [for (final d in daily) asDouble(d['created'])],
            footer: DeltaBadge(
              current: asDouble(totals['created']),
              previous: asDouble(before['created']),
            ),
          ),
          KpiCard(
            label: 'Completion rate',
            value: percentText(completion),
            icon: Icons.task_alt,
            tone: p.success,
            caption: '${asInt(totals['completed'])} done, ${asInt(totals['cancelled'])} cancelled',
            footer: DeltaBadge(current: completion, previous: completionBefore, points: true),
          ),
          KpiCard(
            label: currency.isEmpty ? 'Paid jobs' : 'Paid jobs ($currency)',
            value: currency.isEmpty ? 'None yet' : money(revenue, currency),
            icon: Icons.payments_outlined,
            tone: p.secondary,
            spark: [for (final d in daily) asDouble(d['paid'])],
            footer: DeltaBadge(current: revenue, previous: revenueBefore),
          ),
          KpiCard(
            label: 'Open now',
            value: '${asInt(a['openNow'])}',
            icon: Icons.local_shipping_outlined,
            tone: p.warning,
            caption: summary == null
                ? 'Live map not available'
                : '${asInt(summary['collectorsOnline'])} collectors online, ${asInt(summary['collectorsBusy'])} busy',
            onTap: () => shell.goTo(AdminLinks.live),
          ),
          KpiCard(
            label: 'Active clients',
            value: compact(asInt(clients['active'])),
            icon: Icons.groups_outlined,
            tone: p.tertiary,
            caption: '${asInt(clients['newClients'])} new, ${asInt(clients['returning'])} returning',
            footer: DeltaBadge(
              current: asDouble(clients['active']),
              previous: asDouble(clients['previousActive']),
            ),
          ),
          KpiCard(
            label: 'Average rating',
            value: ratings['average'] == null ? 'No ratings' : asDouble(ratings['average']).toStringAsFixed(2),
            icon: Icons.star_outline,
            tone: p.warning,
            caption: '${asInt(ratings['count'])} ratings',
            footer: DeltaBadge(
              current: ratings['average'] == null ? null : asDouble(ratings['average']),
              previous: ratings['previousAverage'] == null ? null : asDouble(ratings['previousAverage']),
            ),
          ),
          KpiCard(
            label: 'Time to complete',
            value: a['averageCompletionHours'] == null ? 'No data' : minutesText(asDouble(a['averageCompletionHours']) * 60),
            icon: Icons.timer_outlined,
            caption: 'From request to finished',
          ),
          if (wallet != null)
            KpiCard(
              label: 'Wallet balances',
              value: money(wallet['totalPlatformBalance']),
              icon: Icons.account_balance_outlined,
              caption: '${asInt(wallet['activeWalletCount'])} active wallets',
              onTap: () => shell.goTo(AdminLinks.moneyOverview),
            ),
        ],
      ),
    ];
  }

  // charts

  Widget _trend(BuildContext context, Json a) {
    final p = context.palette;
    final daily = objs(a['daily']);
    return ChartPanel(
      title: 'Requests per day',
      subtitle: 'Pointer over the chart to read a day.',
      trailing: TextButton(
        onPressed: () => shell.goTo(AdminLinks.analytics),
        child: const Text('Full analytics'),
      ),
      child: TrendChart(
        labels: [for (final d in daily) dayLabel(d['date'])],
        series: [
          ChartSeries('Created', p.primary, [for (final d in daily) asDouble(d['created'])]),
          ChartSeries('Completed', p.success, [for (final d in daily) asDouble(d['completed'])]),
          ChartSeries('Cancelled', p.danger, [for (final d in daily) asDouble(d['cancelled'])]),
        ],
      ),
    );
  }

  Widget _statusPanel(BuildContext context, Json a) {
    final p = context.palette;
    final byStatus = numMap(a['byStatus']);
    final colors = <String, Color>{
      'PENDING': p.warning,
      'ASSIGNED': p.secondary,
      'ACCEPTED': p.tertiary,
      'IN_PROGRESS': p.primary,
      'COMPLETED': p.success,
      'CANCELLED': p.textMuted,
      'DISPUTED': p.danger,
    };
    final total = byStatus.values.fold<double>(0, (s, v) => s + v);
    return ChartPanel(
      title: 'Where requests stand',
      subtitle: 'Requests created in the period, by status',
      child: DonutChart(
        centerValue: compact(total),
        centerLabel: 'requests',
        slices: [
          for (final e in byStatus.entries)
            if (e.value > 0) DonutSlice(prettyEnum(e.key), e.value, colors[e.key] ?? p.primary),
        ],
      ),
    );
  }

  Widget _hoursPanel(BuildContext context, Json a) {
    final p = context.palette;
    final hours = nums(a['byHourUtc']);
    final offset = DateTime.now().timeZoneOffset.inHours;
    // The server counts in UTC. Shift to the viewer's hours so the chart reads in local time.
    final local = List<double>.filled(24, 0);
    for (var i = 0; i < hours.length && i < 24; i++) {
      local[((i + offset) % 24 + 24) % 24] += hours[i];
    }
    return ChartPanel(
      title: 'Busiest hours',
      subtitle: 'When people ask, in your local time',
      child: ColumnChart(
        labels: [for (var h = 0; h < 24; h++) h.toString().padLeft(2, '0')],
        values: local,
        color: p.primary,
        showEvery: 3,
        unit: 'requests',
      ),
    );
  }

  Widget _areasPanel(BuildContext context, Json a) {
    final p = context.palette;
    final areas = objs(a['topAreas']);
    final maxValue = areas.fold<double>(0, (m, r) => asDouble(r['requests']) > m ? asDouble(r['requests']) : m);
    return ChartPanel(
      title: 'Top areas',
      subtitle: 'Where requests come from',
      child: areas.isEmpty
          ? const AllClear('No requests in this period yet.')
          : Column(
              children: [
                for (final r in areas)
                  BarRow(
                    label: text(r['area']),
                    value: asDouble(r['requests']),
                    maxValue: maxValue,
                    trailing: '${asInt(r['requests'])}',
                    color: p.secondary,
                  ),
              ],
            ),
    );
  }

  Widget _wastePanel(BuildContext context, Json a) {
    final p = context.palette;
    final byType = numMap(a['byType']);
    final waste = numMap(a['byWasteType']);
    final maxValue = waste.values.fold<double>(0, (m, v) => v > m ? v : m);
    return ChartPanel(
      title: 'What is collected',
      subtitle: '${(byType['PICKUP'] ?? 0).toStringAsFixed(0)} pickups and ${(byType['SEPTIC'] ?? 0).toStringAsFixed(0)} septic services',
      child: Column(
        children: [
          for (final e in waste.entries)
            BarRow(
              label: prettyEnum(e.key),
              value: e.value,
              maxValue: maxValue,
              trailing: e.value.toStringAsFixed(0),
              color: p.tertiary,
            ),
        ],
      ),
    );
  }

  // people

  Widget _peoplePanel(BuildContext context, Json users) {
    final p = context.palette;
    final byRole = numMap(users['byRole']);
    final colors = <String, Color>{
      'CLIENT': p.primary,
      'COLLECTOR': p.success,
      'ADMIN': p.danger,
      'OPERATIONS': p.secondary,
      'FINANCE': p.warning,
      'SUPPORT': p.tertiary,
    };
    final joined = objs(users['joinedPerDay']);
    return ChartPanel(
      title: 'People',
      subtitle: '${asInt(users['joinedLast30Days'])} joined in 30 days',
      trailing: TextButton(
        onPressed: () => shell.goTo(AdminLinks.users),
        child: const Text('Users'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DonutChart(
            size: 130,
            centerValue: compact(asInt(users['total'])),
            centerLabel: 'accounts',
            slices: [
              for (final e in byRole.entries)
                if (e.value > 0) DonutSlice(prettyEnum(e.key), e.value, colors[e.key] ?? p.primary),
            ],
          ),
          const SizedBox(height: 14),
          Sparkline(values: [for (final d in joined) asDouble(d['count'])], color: p.primary),
          const SizedBox(height: 4),
          DeltaBadge(
            current: asDouble(users['joinedLast30Days']),
            previous: asDouble(users['joinedPrevious30Days']),
          ),
        ],
      ),
    );
  }

  Widget _queuePanel(BuildContext context, Json? users, Json? apps) {
    final p = context.palette;
    final byStatus = numMap(apps?['byStatus'] ?? users?['applicationsByStatus']);
    final colors = <String, Color>{
      'SUBMITTED': p.warning,
      'PROCESSING': p.secondary,
      'MORE_INFO_NEEDED': p.tertiary,
      'VERIFIED': p.primary,
      'ACCEPTED': p.success,
      'REJECTED': p.danger,
      'DRAFT': p.textMuted,
      'WITHDRAWN': p.outline,
    };
    return ChartPanel(
      title: 'Collector applications',
      subtitle: apps == null ? null : '${asInt(apps['awaitingReview'])} waiting, ${asInt(apps['unassigned'])} not picked up',
      trailing: TextButton(
        onPressed: () => shell.goTo(AdminLinks.applications),
        child: const Text('Review'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StackedBar(parts: [
            for (final e in byStatus.entries) DonutSlice(prettyEnum(e.key), e.value, colors[e.key] ?? p.primary),
          ]),
          const SizedBox(height: 10),
          for (final e in byStatus.entries)
            if (e.value > 0)
              FactRow(label: prettyEnum(e.key), value: e.value.toStringAsFixed(0), tone: colors[e.key]),
        ],
      ),
    );
  }

  Widget _fieldPanel(BuildContext context, Json live) {
    final p = context.palette;
    final s = obj(live['summary']);
    return ChartPanel(
      title: 'In the field right now',
      trailing: TextButton(
        onPressed: () => shell.goTo(AdminLinks.live),
        child: const Text('Open map'),
      ),
      child: Column(
        children: [
          FactRow(label: 'Collectors online', value: '${asInt(s['collectorsOnline'])}', tone: p.success),
          FactRow(label: 'Carrying a job', value: '${asInt(s['collectorsBusy'])}'),
          FactRow(label: 'Free to take work', value: '${asInt(s['collectorsIdle'])}'),
          FactRow(label: 'Waiting for a collector', value: '${asInt(s['jobsWaiting'])}', tone: p.warning),
          FactRow(label: 'In progress', value: '${asInt(s['jobsActive'])}'),
          FactRow(label: 'Running late', value: '${asInt(s['jobsLate'])}', tone: asInt(s['jobsLate']) > 0 ? p.danger : null),
          if (live['locationsAvailable'] == false)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Collector positions could not be read from the auth service.',
                style: TextStyle(color: p.danger, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _healthPanel(BuildContext context, Json health) {
    final p = context.palette;
    final checks = objs(health['checks']);
    return ChartPanel(
      title: 'Platform health',
      trailing: TextButton(
        onPressed: () => shell.goTo(AdminLinks.system),
        child: const Text('Details'),
      ),
      child: Column(
        children: [
          for (final c in checks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Dot(color: healthColor(context, text(c['status']))),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text(c['label']), style: TextStyle(color: p.textStrong, fontSize: 13))),
                  Text(
                    '${asInt(c['latencyMs'])} ms',
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Color healthColor(BuildContext context, String status) {
  final p = context.palette;
  switch (status) {
    case 'UP':
      return p.success;
    case 'REACHABLE':
      return p.warning;
    case 'DOWN':
      return p.danger;
    default:
      return p.textMuted;
  }
}
