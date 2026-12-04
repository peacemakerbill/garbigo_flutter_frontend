import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/admin/admin_charts.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/async_page.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Trends and breakdowns for any period from a week to a year, each compared with the period before it. The daily
/// figures can be copied as CSV for a spreadsheet.
class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  int _days = 30;
  Json? _latest;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(child: RangeBar(days: _days, onChanged: (v) => setState(() => _days = v))),
              OutlinedButton.icon(
                onPressed: _copyCsv,
                icon: Icon(Icons.copy_all_outlined, size: 18, color: p.textStrong),
                label: const Text('Copy CSV'),
              ),
            ],
          ),
        ),
        Expanded(
          child: AsyncPage(
            key: ValueKey<int>(_days),
            title: 'Analytics',
            subtitle: 'The last $_days days, compared with the $_days before. Days follow UTC.',
            load: (ref) async {
              final body = await getRaw(ref, collectionDioProvider, '/admin/analytics/overview', query: {'days': _days});
              final data = asJson(body);
              _latest = data;
              return data;
            },
            builder: (context, data) => _content(context, data),
          ),
        ),
      ],
    );
  }

  void _copyCsv() {
    final data = _latest;
    if (data == null) {
      Helpers.showToast('Nothing to copy yet.', isError: true);
      return;
    }
    final rows = objs(data['daily']);
    final currency = text(data['primaryCurrency']);
    final buffer = StringBuffer('date,created,completed,cancelled,paid${currency.isEmpty ? '' : ' $currency'}\n');
    for (final r in rows) {
      buffer.writeln([r['date'], r['created'], r['completed'], r['cancelled'], r['paid']].map(csvCell).join(','));
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    Helpers.showToast('Copied ${rows.length} days as CSV.');
  }

  Widget _content(BuildContext context, Json a) {
    final p = context.palette;
    final totals = obj(a['totals']);
    final before = obj(a['previous']);
    final daily = objs(a['daily']);
    final labels = [for (final d in daily) dayLabel(d['date'])];
    final currency = text(a['primaryCurrency']);

    double? rate(Json j, String key) => j[key] == null ? null : asDouble(j[key]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdaptiveGrid(
          minTileWidth: 225,
          children: [
            KpiCard(
              label: 'Created',
              value: compact(asInt(totals['created'])),
              icon: Icons.add_box_outlined,
              spark: [for (final d in daily) asDouble(d['created'])],
              footer: DeltaBadge(current: asDouble(totals['created']), previous: asDouble(before['created'])),
            ),
            KpiCard(
              label: 'Completed',
              value: compact(asInt(totals['completed'])),
              icon: Icons.task_alt,
              tone: p.success,
              spark: [for (final d in daily) asDouble(d['completed'])],
              footer: DeltaBadge(current: asDouble(totals['completed']), previous: asDouble(before['completed'])),
            ),
            KpiCard(
              label: 'Cancelled',
              value: compact(asInt(totals['cancelled'])),
              icon: Icons.cancel_outlined,
              tone: p.danger,
              footer: DeltaBadge(
                current: asDouble(totals['cancelled']),
                previous: asDouble(before['cancelled']),
                lowerIsBetter: true,
              ),
            ),
            KpiCard(
              label: 'Disputed',
              value: compact(asInt(totals['disputed'])),
              icon: Icons.report_gmailerrorred_outlined,
              tone: p.warning,
              footer: DeltaBadge(
                current: asDouble(totals['disputed']),
                previous: asDouble(before['disputed']),
                lowerIsBetter: true,
              ),
            ),
            KpiCard(
              label: 'Completion rate',
              value: percentText(rate(totals, 'completionRate')),
              icon: Icons.percent,
              tone: p.success,
              caption: 'Of jobs that finished',
              footer: DeltaBadge(
                current: rate(totals, 'completionRate'),
                previous: rate(before, 'completionRate'),
                points: true,
              ),
            ),
            KpiCard(
              label: 'Cancellation rate',
              value: percentText(rate(totals, 'cancellationRate')),
              icon: Icons.percent,
              tone: p.danger,
              footer: DeltaBadge(
                current: rate(totals, 'cancellationRate'),
                previous: rate(before, 'cancellationRate'),
                points: true,
                lowerIsBetter: true,
              ),
            ),
            KpiCard(
              label: 'Dispute rate',
              value: percentText(rate(totals, 'disputeRate')),
              icon: Icons.percent,
              tone: p.warning,
              footer: DeltaBadge(
                current: rate(totals, 'disputeRate'),
                previous: rate(before, 'disputeRate'),
                points: true,
                lowerIsBetter: true,
              ),
            ),
            KpiCard(
              label: 'Time to complete',
              value: a['averageCompletionHours'] == null ? 'No data' : minutesText(asDouble(a['averageCompletionHours']) * 60),
              icon: Icons.timer_outlined,
              caption: 'Average, request to finished',
            ),
          ],
        ),
        const SizedBox(height: 14),
        ChartPanel(
          title: 'Requests per day',
          subtitle: 'Pointer over the chart to read a day.',
          child: TrendChart(
            height: 260,
            labels: labels,
            series: [
              ChartSeries('Created', p.primary, [for (final d in daily) asDouble(d['created'])]),
              ChartSeries('Completed', p.success, [for (final d in daily) asDouble(d['completed'])]),
              ChartSeries('Cancelled', p.danger, [for (final d in daily) asDouble(d['cancelled'])]),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _money(context, a, daily, labels, currency),
        const SizedBox(height: 14),
        PanelRow(children: [
          _status(context, a),
          _type(context, a),
          _hours(context, a),
          _weekdays(context, a),
          _areas(context, a),
          _waste(context, a),
          _ratings(context, a),
          _clients(context, a),
        ]),
      ],
    );
  }

  Widget _money(BuildContext context, Json a, List<Json> daily, List<String> labels, String currency) {
    final p = context.palette;
    final paid = numMap(a['paidByCurrency']);
    final before = numMap(a['previousPaidByCurrency']);
    return ChartPanel(
      title: 'Paid jobs',
      subtitle: 'Priced requests created in the period whose payment went through',
      child: paid.isEmpty
          ? const AllClear('No paid jobs in this period.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in paid.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            money(e.value, e.key),
                            style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                        ),
                        DeltaBadge(current: e.value, previous: before[e.key] ?? 0),
                      ],
                    ),
                  ),
                if (currency.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Per day in $currency', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                  const SizedBox(height: 6),
                  ColumnChart(
                    height: 150,
                    labels: labels,
                    values: [for (final d in daily) asDouble(d['paid'])],
                    color: p.secondary,
                    showEvery: labels.length > 14 ? (labels.length / 7).ceil() : 1,
                    unit: currency,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _status(BuildContext context, Json a) {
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
    return ChartPanel(
      title: 'Requests by status',
      subtitle: 'Created in the period, as they stand now',
      child: DonutChart(
        centerValue: compact(byStatus.values.fold<double>(0, (s, v) => s + v)),
        centerLabel: 'requests',
        slices: [
          for (final e in byStatus.entries)
            if (e.value > 0) DonutSlice(prettyEnum(e.key), e.value, colors[e.key] ?? p.primary),
        ],
      ),
    );
  }

  Widget _type(BuildContext context, Json a) {
    final p = context.palette;
    final byType = numMap(a['byType']);
    return ChartPanel(
      title: 'Pickups and septic services',
      child: DonutChart(
        centerValue: compact(byType.values.fold<double>(0, (s, v) => s + v)),
        centerLabel: 'requests',
        slices: [
          DonutSlice('Pickups', byType['PICKUP'] ?? 0, p.primary),
          DonutSlice('Septic services', byType['SEPTIC'] ?? 0, p.tertiary),
        ],
      ),
    );
  }

  Widget _hours(BuildContext context, Json a) {
    final p = context.palette;
    final hours = nums(a['byHourUtc']);
    final offset = DateTime.now().timeZoneOffset.inHours;
    final local = List<double>.filled(24, 0);
    for (var i = 0; i < hours.length && i < 24; i++) {
      local[((i + offset) % 24 + 24) % 24] += hours[i];
    }
    return ChartPanel(
      title: 'Busiest hours',
      subtitle: 'In your local time',
      child: ColumnChart(
        labels: [for (var h = 0; h < 24; h++) h.toString().padLeft(2, '0')],
        values: local,
        color: p.primary,
        showEvery: 3,
        unit: 'requests',
      ),
    );
  }

  Widget _weekdays(BuildContext context, Json a) {
    final p = context.palette;
    return ChartPanel(
      title: 'Busiest days of the week',
      subtitle: 'Days follow UTC',
      child: ColumnChart(
        labels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        values: nums(a['byWeekdayUtc']),
        color: p.secondary,
        unit: 'requests',
      ),
    );
  }

  Widget _areas(BuildContext context, Json a) {
    final p = context.palette;
    final areas = objs(a['topAreas']);
    final maxValue = areas.fold<double>(0, (m, r) => asDouble(r['requests']) > m ? asDouble(r['requests']) : m);
    return ChartPanel(
      title: 'Top areas',
      subtitle: 'Requests, and how many were completed',
      child: areas.isEmpty
          ? const AllClear('No requests in this period.')
          : Column(
              children: [
                for (final r in areas)
                  BarRow(
                    label: text(r['area']),
                    value: asDouble(r['requests']),
                    maxValue: maxValue,
                    trailing: '${asInt(r['completed'])} of ${asInt(r['requests'])}',
                    color: p.secondary,
                  ),
              ],
            ),
    );
  }

  Widget _waste(BuildContext context, Json a) {
    final p = context.palette;
    final waste = numMap(a['byWasteType']);
    final maxValue = waste.values.fold<double>(0, (m, v) => v > m ? v : m);
    return ChartPanel(
      title: 'Kinds of waste',
      subtitle: 'Pickups only',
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

  Widget _ratings(BuildContext context, Json a) {
    final p = context.palette;
    final ratings = obj(a['ratings']);
    final distribution = nums(ratings['distribution']);
    final maxValue = distribution.fold<double>(0, (m, v) => v > m ? v : m);
    return ChartPanel(
      title: 'Ratings',
      subtitle: ratings['average'] == null
          ? 'No ratings in this period'
          : '${asDouble(ratings['average']).toStringAsFixed(2)} on average from ${asInt(ratings['count'])} ratings',
      trailing: DeltaBadge(
        current: ratings['average'] == null ? null : asDouble(ratings['average']),
        previous: ratings['previousAverage'] == null ? null : asDouble(ratings['previousAverage']),
      ),
      child: Column(
        children: [
          for (var stars = 5; stars >= 1; stars--)
            BarRow(
              label: '$stars star${stars == 1 ? '' : 's'}',
              value: stars - 1 < distribution.length ? distribution[stars - 1] : 0,
              maxValue: maxValue,
              color: stars >= 4 ? p.success : (stars == 3 ? p.warning : p.danger),
            ),
        ],
      ),
    );
  }

  Widget _clients(BuildContext context, Json a) {
    final p = context.palette;
    final c = obj(a['clients']);
    return ChartPanel(
      title: 'Clients',
      subtitle: '${asInt(c['active'])} placed a request in the period',
      trailing: DeltaBadge(current: asDouble(c['active']), previous: asDouble(c['previousActive'])),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StackedBar(parts: [
            DonutSlice('New', asDouble(c['newClients']), p.primary),
            DonutSlice('Returning', asDouble(c['returning']), p.success),
          ]),
          const SizedBox(height: 10),
          FactRow(label: 'New clients', value: '${asInt(c['newClients'])}', tone: p.primary),
          FactRow(label: 'Returning clients', value: '${asInt(c['returning'])}', tone: p.success),
        ],
      ),
    );
  }
}
