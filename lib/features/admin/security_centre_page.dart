import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/admin/admin_charts.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/async_page.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:garbigo_frontend/features/admin/admin_links.dart';

/// Who is signing in, what went wrong, and what the account base looks like. Counts and the latest security events
/// only, never passwords, tokens or personal details.
class SecurityCentrePage extends StatelessWidget {
  const SecurityCentrePage({super.key, required this.shell});

  final ShellController shell;

  static const Set<String> _serious = {
    'ACCOUNT_LOCKED',
    'SUSPICIOUS_SIGN_IN',
    'TOKEN_REPLAY_ATTEMPT',
    'UNAUTHORIZED_SIGN_IN_REPORTED',
    'ADMIN_CONFIG_INVALID_ENTRY',
    'ADMIN_CONFIG_DRIFT',
  };

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Security centre',
      subtitle: 'Sign-ins, risk and accounts across the platform.',
      load: (ref) async {
        final results = await Future.wait<Json?>([
          getJson(ref, usersDioProvider, '/security/admin/summary'),
          getJson(ref, usersDioProvider, '/users/admin/overview'),
        ]);
        return <String, dynamic>{'security': results[0], 'users': results[1]};
      },
      builder: (context, data) {
        final security = data['security'] == null ? null : obj(data['security']);
        final users = data['users'] == null ? null : obj(data['users']);
        if (security == null && users == null) {
          return const EmptyPane(
            title: 'The auth service did not answer',
            message: 'Only administrators can open this page, and the auth service must be running with the latest update.',
            icon: Icons.lock_outline,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (security != null) ..._security(context, security),
            if (users != null) ...[
              const SizedBox(height: 14),
              ..._accounts(context, users),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _security(BuildContext context, Json s) {
    final p = context.palette;
    final perDay = objs(s['signInsPerDay']);
    final failed24 = asInt(s['failedSignInsLast24h']);
    final total24 = asInt(s['signInsLast24h']);
    final reasons = numMap(s['failureReasonsLast7Days']);
    final events = numMap(s['eventsLast7Days']);
    final reasonMax = reasons.values.fold<double>(0, (m, v) => v > m ? v : m);
    final eventMax = events.values.fold<double>(0, (m, v) => v > m ? v : m);
    final recent = objs(s['recentEvents']);
    final high = asInt(s['highRiskSignInsLast7Days']);
    return [
      AdaptiveGrid(
        minTileWidth: 225,
        children: [
          KpiCard(
            label: 'Sign-ins, 24 hours',
            value: compact(total24),
            icon: Icons.login,
            caption: '${total24 - failed24} worked, $failed24 failed',
          ),
          KpiCard(
            label: 'Failed share',
            value: total24 == 0 ? 'No data' : percentText(failed24 / total24),
            icon: Icons.gpp_maybe_outlined,
            tone: failed24 > 0 && total24 > 0 && failed24 / total24 > 0.3 ? p.danger : p.warning,
            caption: 'Of sign-ins in 24 hours',
          ),
          KpiCard(
            label: 'High risk, 7 days',
            value: '$high',
            icon: Icons.warning_amber_outlined,
            tone: high > 0 ? p.danger : p.success,
            caption: '${asInt(s['mediumRiskSignInsLast7Days'])} medium risk',
          ),
          KpiCard(
            label: 'Active sessions',
            value: compact(asInt(s['activeSessions'])),
            icon: Icons.devices_other_outlined,
            tone: p.secondary,
            caption: '${asInt(s['trustedDevices'])} trusted devices',
          ),
        ],
      ),
      const SizedBox(height: 14),
      ChartPanel(
        title: 'Sign-ins per day',
        subtitle: 'The last 14 days, UTC',
        child: TrendChart(
          labels: [for (final d in perDay) dayLabel(d['date'])],
          series: [
            ChartSeries('Worked', p.success, [for (final d in perDay) asDouble(d['succeeded'])]),
            ChartSeries('Failed', p.danger, [for (final d in perDay) asDouble(d['failed'])]),
          ],
        ),
      ),
      const SizedBox(height: 14),
      PanelRow(children: [
        ChartPanel(
          title: 'Why sign-ins failed',
          subtitle: 'Last 7 days',
          child: reasons.isEmpty
              ? const AllClear('No failed sign-ins this week.')
              : Column(
                  children: [
                    for (final e in reasons.entries)
                      BarRow(
                        label: prettyEnum(e.key),
                        value: e.value,
                        maxValue: reasonMax,
                        trailing: e.value.toStringAsFixed(0),
                        color: p.danger,
                      ),
                  ],
                ),
        ),
        ChartPanel(
          title: 'Security events',
          subtitle: 'By kind, last 7 days',
          child: events.isEmpty
              ? const AllClear('No security events this week.')
              : Column(
                  children: [
                    for (final e in events.entries)
                      BarRow(
                        label: prettyEnum(e.key),
                        value: e.value,
                        maxValue: eventMax,
                        trailing: e.value.toStringAsFixed(0),
                        color: _serious.contains(e.key) ? p.danger : p.secondary,
                      ),
                  ],
                ),
        ),
      ]),
      const SizedBox(height: 14),
      ChartPanel(
        title: 'Latest security events',
        subtitle: 'The newest ${recent.length}',
        child: recent.isEmpty
            ? const AllClear('Nothing has been recorded yet.')
            : Column(
                children: [
                  for (final e in recent)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Pill(
                                prettyEnum(text(e['type'])),
                                color: _serious.contains(text(e['type'])) ? p.danger : p.secondary,
                              ),
                              const Spacer(),
                              Text(ago(e['occurredAt']), style: TextStyle(color: p.textMuted, fontSize: 12)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            text(e['detail']).isEmpty ? 'No detail' : text(e['detail']),
                            style: TextStyle(color: p.textStrong, fontSize: 13),
                          ),
                          Text(
                            [
                              if (text(e['ip']).isNotEmpty) text(e['ip']),
                              if (text(e['userId']).isNotEmpty) 'user ${text(e['userId'])}',
                            ].join(', '),
                            style: TextStyle(color: p.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    ];
  }

  List<Widget> _accounts(BuildContext context, Json u) {
    final p = context.palette;
    final byRole = numMap(u['byRole']);
    final colors = <String, Color>{
      'CLIENT': p.primary,
      'COLLECTOR': p.success,
      'ADMIN': p.danger,
      'OPERATIONS': p.secondary,
      'FINANCE': p.warning,
      'SUPPORT': p.tertiary,
    };
    final joined = objs(u['joinedPerDay']);
    return [
      SectionLabel(
        'Accounts',
        trailing: TextButton(
          onPressed: () => shell.goTo(AdminLinks.users),
          child: const Text('Open users'),
        ),
      ),
      AdaptiveGrid(
        minTileWidth: 225,
        children: [
          KpiCard(label: 'Accounts', value: compact(asInt(u['total'])), icon: Icons.groups_outlined),
          KpiCard(
            label: 'Active',
            value: compact(asInt(u['active'])),
            icon: Icons.verified_user_outlined,
            tone: p.success,
            caption: '${asInt(u['inactive'])} switched off, ${asInt(u['archived'])} archived',
          ),
          KpiCard(
            label: 'Email not verified',
            value: compact(asInt(u['unverified'])),
            icon: Icons.mark_email_unread_outlined,
            tone: p.warning,
          ),
          KpiCard(
            label: 'Joined, 30 days',
            value: compact(asInt(u['joinedLast30Days'])),
            icon: Icons.person_add_alt_outlined,
            tone: p.tertiary,
            caption: '${asInt(u['joinedLast7Days'])} in the last 7 days',
            footer: DeltaBadge(
              current: asDouble(u['joinedLast30Days']),
              previous: asDouble(u['joinedPrevious30Days']),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      PanelRow(children: [
        ChartPanel(
          title: 'Accounts by role',
          subtitle: 'Archived accounts are not counted',
          child: DonutChart(
            centerValue: compact(byRole.values.fold<double>(0, (s, v) => s + v)),
            centerLabel: 'accounts',
            slices: [
              for (final e in byRole.entries)
                if (e.value > 0) DonutSlice(prettyEnum(e.key), e.value, colors[e.key] ?? p.primary),
            ],
          ),
        ),
        ChartPanel(
          title: 'New accounts per day',
          subtitle: 'The last 30 days',
          child: ColumnChart(
            labels: [for (final d in joined) dayLabel(d['date'])],
            values: [for (final d in joined) asDouble(d['count'])],
            color: p.primary,
            showEvery: 5,
            unit: 'accounts',
          ),
        ),
      ]),
    ];
  }
}
