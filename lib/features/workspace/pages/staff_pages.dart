import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/profile_card.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/widgets/async_page.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/widgets/home_widgets.dart';
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

enum StatsSection { requests, perDay, collectors, revenue, complaints }

String _two(int value) => value.toString().padLeft(2, '0');

Map<String, double> _numberMap(dynamic value) {
  if (value is! Map) return const {};
  return value.map((key, v) => MapEntry(key.toString(), asDouble(v)));
}

/// Platform numbers for admin and operations. Each panel is skipped when the
/// service refuses it, so a role with narrower access still sees what it may.
class StatsOverviewPage extends StatelessWidget {
  const StatsOverviewPage({
    super.key,
    required this.title,
    required this.subtitle,
    this.shell,
    this.requestsIndex,
    this.complaintsIndex,
    this.peopleIndex,
    this.collectorsIndex,
    this.sections = const {
      StatsSection.requests,
      StatsSection.perDay,
      StatsSection.collectors,
      StatsSection.revenue,
      StatsSection.complaints,
    },
  });

  final String title;
  final String subtitle;
  final Set<StatsSection> sections;

  /// Lets the numbers open the page behind them. Each index is a page of this dashboard, and a number without one stays plain.
  final ShellController? shell;
  final int? requestsIndex;
  final int? complaintsIndex;
  final int? peopleIndex;
  final int? collectorsIndex;

  VoidCallback? _go(int? index) {
    final target = shell;
    if (target == null || index == null) return null;
    return () => target.goTo(index);
  }

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: title,
      subtitle: subtitle,
      load: (ref) async {
        final futures = <String, Future<dynamic>>{
          if (sections.contains(StatsSection.requests) ||
              sections.contains(StatsSection.complaints))
            'stats': tryRequest(ref, collectionDioProvider, '/admin/stats'),
          if (sections.contains(StatsSection.perDay))
            'perDay': tryRequest(
              ref,
              collectionDioProvider,
              '/admin/stats/requests-per-day',
              query: {'days': 14},
            ),
          if (sections.contains(StatsSection.collectors))
            'collectors': tryRequest(
              ref,
              collectionDioProvider,
              '/admin/stats/collectors',
              query: {'limit': 5},
            ),
          if (sections.contains(StatsSection.revenue))
            'revenue': tryRequest(ref, collectionDioProvider, '/admin/stats/revenue'),
          if (sections.contains(StatsSection.complaints))
            'complaintStats':
                tryRequest(ref, collectionDioProvider, '/admin/stats/complaints'),
        };
        final keys = futures.keys.toList();
        final values = await Future.wait(futures.values);
        return {for (var i = 0; i < keys.length; i++) keys[i]: values[i]};
      },
      builder: (context, data) {
        final p = context.palette;
        final stats = data['stats'] == null ? null : asJson(data['stats']);
        final perDay = data['perDay'] == null ? <Json>[] : extractItems(data['perDay']);
        final collectors =
            data['collectors'] == null ? <Json>[] : extractItems(data['collectors']);
        final revenue = data['revenue'] == null ? null : asJson(data['revenue']);
        final complaintStats =
            data['complaintStats'] == null ? null : asJson(data['complaintStats']);

        if (stats == null && perDay.isEmpty && collectors.isEmpty &&
            revenue == null && complaintStats == null) {
          return const EmptyPane(
            title: 'No numbers available',
            message:
                'The collection service did not return any statistics for this account. '
                'Check that it is running and that your role may read them.',
            icon: Icons.lock_outline,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeHero(
              facts: [
                if (stats != null && sections.contains(StatsSection.requests))
                  HeroFact(Icons.hourglass_empty, '${asInt(stats['collectionsPending'])} pickups pending'),
                if (stats != null && sections.contains(StatsSection.complaints))
                  HeroFact(Icons.flag_outlined, '${asInt(stats['complaintsOpen'])} open complaints'),
              ],
            ),
            const SizedBox(height: 14),
            if (stats != null && sections.contains(StatsSection.requests))
              AdaptiveGrid(
                minTileWidth: 210,
                children: [
                  StatTile(
                    label: 'Pickups pending',
                    onTap: _go(requestsIndex),
                    value: '${asInt(stats['collectionsPending'])}',
                    icon: Icons.hourglass_empty,
                    tone: p.warning,
                  ),
                  StatTile(
                    label: 'Pickups assigned',
                    onTap: _go(requestsIndex),
                    value: '${asInt(stats['collectionsAssigned'])}',
                    icon: Icons.assignment_ind_outlined,
                    tone: p.secondary,
                  ),
                  StatTile(
                    label: 'Pickups completed',
                    onTap: _go(requestsIndex),
                    value: '${asInt(stats['collectionsCompleted'])}',
                    icon: Icons.task_alt_outlined,
                    tone: p.success,
                  ),
                  StatTile(
                    label: 'Cancelled',
                    onTap: _go(requestsIndex),
                    value: '${asInt(stats['collectionsCancelled'])}',
                    icon: Icons.cancel_outlined,
                    tone: p.danger,
                  ),
                  StatTile(
                    label: 'Clients',
                    onTap: _go(peopleIndex),
                    value: '${asInt(stats['registeredClientsCached'])}',
                    icon: Icons.people_outline,
                  ),
                  StatTile(
                    label: 'Collectors',
                    onTap: _go(collectorsIndex),
                    value: '${asInt(stats['registeredCollectorsCached'])}',
                    icon: Icons.badge_outlined,
                  ),
                  StatTile(
                    label: 'Active schedules',
                    value: '${asInt(stats['activeSchedules'])}',
                    icon: Icons.event_repeat_outlined,
                  ),
                  StatTile(
                    label: 'Average rating',
                    value: stats['averageRating'] == null
                        ? '-'
                        : asDouble(stats['averageRating']).toStringAsFixed(1),
                    caption: '${asInt(stats['totalRatings'])} ratings',
                    icon: Icons.star_outline,
                    tone: p.tertiary,
                  ),
                ],
              ),
            if (stats != null && sections.contains(StatsSection.complaints)) ...[
              const SectionLabel('Complaints'),
              AdaptiveGrid(
                minTileWidth: 210,
                children: [
                  StatTile(
                    label: 'Open',
                    onTap: _go(complaintsIndex),
                    value: '${asInt(stats['complaintsOpen'])}',
                    icon: Icons.flag_outlined,
                    tone: p.warning,
                  ),
                  StatTile(
                    label: 'In review',
                    onTap: _go(complaintsIndex),
                    value: '${asInt(stats['complaintsInReview'])}',
                    icon: Icons.manage_search,
                    tone: p.secondary,
                  ),
                  StatTile(
                    label: 'Resolved',
                    onTap: _go(complaintsIndex),
                    value: '${asInt(stats['complaintsResolved'])}',
                    icon: Icons.verified_outlined,
                    tone: p.success,
                  ),
                  if (complaintStats != null)
                    StatTile(
                      label: 'Stale and unresolved',
                      onTap: _go(complaintsIndex),
                      value: '${asInt(complaintStats['staleUnresolved'])}',
                      caption: 'older than ${asInt(complaintStats['staleAfterDays'])} days',
                      icon: Icons.schedule_outlined,
                      tone: p.danger,
                    ),
                ],
              ),
              if (complaintStats != null &&
                  _numberMap(complaintStats['byCategory']).isNotEmpty)
                _breakdown(context, 'Complaints by category',
                    _numberMap(complaintStats['byCategory'])),
            ],
            if (stats != null && sections.contains(StatsSection.requests)) ...[
              if (_numberMap(stats['collectionsByStatus']).isNotEmpty)
                _breakdown(context, 'Pickups by status',
                    _numberMap(stats['collectionsByStatus'])),
              if (_numberMap(stats['sewageByStatus']).isNotEmpty)
                _breakdown(context, 'Septic services by status',
                    _numberMap(stats['sewageByStatus'])),
              if (_numberMap(stats['paymentStatusCounts']).isNotEmpty)
                _breakdown(context, 'Payments by status',
                    _numberMap(stats['paymentStatusCounts'])),
            ],
            if (perDay.isNotEmpty) ...[
              const SectionLabel('Requests per day (last 14 days)'),
              Panel(child: _DayChart(rows: perDay)),
            ],
            if (revenue != null) ...[
              const SectionLabel('Revenue from requests'),
              _revenue(context, revenue),
            ],
            if (collectors.isNotEmpty) ...[
              const SectionLabel('Top collectors'),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    for (final row in collectors)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.badge_outlined, color: p.primary),
                        title: Text(
                          (row['name'] ?? 'Collector').toString(),
                          style: TextStyle(
                            color: p.textStrong,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${asInt(row['completedJobs'])} done, '
                          '${asInt(row['openJobs'])} open, '
                          '${asInt(row['disputedJobs'])} disputed',
                          style: TextStyle(color: p.textMuted),
                        ),
                        trailing: Text(
                          row['averageRating'] == null
                              ? 'Unrated'
                              : '${asDouble(row['averageRating']).toStringAsFixed(1)} stars',
                          style: TextStyle(
                            color: p.textStrong,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _breakdown(BuildContext context, String title, Map<String, double> values) {
    final maxValue = values.values.fold<double>(0, (a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(title),
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (final entry in values.entries)
                BarRow(
                  label: prettyEnum(entry.key),
                  value: entry.value,
                  maxValue: maxValue,
                  color: toneForStatus(context, entry.key),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _revenue(BuildContext context, Json revenue) {
    final p = context.palette;
    final rows = revenue['byCurrency'];
    final list = rows is List ? rows.whereType<Map>().map((e) => Json.from(e)).toList() : <Json>[];
    if (list.isEmpty) {
      return const Panel(child: Text('No paid requests in this period yet.'));
    }
    return AdaptiveGrid(
      minTileWidth: 300,
      children: [
        for (final row in list)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (row['currency'] ?? '').toString(),
                  style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  money(row['paidTotal'], (row['currency'] ?? 'USD').toString()),
                  style: TextStyle(
                    color: p.textStrong,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${asInt(row['paidCount'])} paid',
                  style: TextStyle(color: p.textMuted),
                ),
                const Divider(height: 22),
                Text(
                  'Outstanding ${money(row['outstandingTotal'], (row['currency'] ?? 'USD').toString())} '
                  '(${asInt(row['outstandingCount'])})',
                  style: TextStyle(color: p.textStrong),
                ),
                Text(
                  'Refunded ${money(row['refundedTotal'], (row['currency'] ?? 'USD').toString())} '
                  '(${asInt(row['refundedCount'])})',
                  style: TextStyle(color: p.textStrong),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayChart extends StatelessWidget {
  const _DayChart({required this.rows});

  final List<Json> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxValue = rows.fold<double>(
      1,
      (m, r) => asDouble(r['total']) > m ? asDouble(r['total']) : m,
    );
    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final row in rows)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${asInt(row['total'])}',
                      style: TextStyle(color: p.textMuted, fontSize: 10),
                    ),
                    const SizedBox(height: 4),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: asDouble(row['total']) / maxValue,
                      ),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (context, ratio, _) => Container(
                        height: 4 + ratio * 100,
                        decoration: BoxDecoration(
                          color: p.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _label(row['date']),
                      style: TextStyle(color: p.textMuted, fontSize: 9.5),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _label(dynamic date) {
    final parsed = DateTime.tryParse((date ?? '').toString());
    if (parsed == null) return '';
    return '${_two(parsed.day)}/${_two(parsed.month)}';
  }
}

// ------------------------------------------------------------ list pages

class StaffRequestsPage extends StatelessWidget {
  const StaffRequestsPage({super.key, required this.kind, this.canEdit = true});

  final RequestKind kind;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      key: ValueKey('staff-${kind.path}-$canEdit'),
      title: kind.plural,
      subtitle: canEdit
          ? 'Every request on the platform. Assign collectors and fix statuses.'
          : 'Every request on the platform.',
      client: collectionDioProvider,
      path: '/admin/${kind.adminPath}',
      filters: [
        const FilterSpec(name: 'status', label: 'Status', options: requestStatusChoices),
        const FilterSpec(
          name: 'paymentStatus',
          label: 'Payment',
          options: paymentStatusChoices,
        ),
        if (!kind.isSewage)
          const FilterSpec(name: 'wasteType', label: 'Waste', options: wasteChoices),
        const FilterSpec(name: 'clientId', label: 'Client id'),
        const FilterSpec(name: 'collectorId', label: 'Collector id'),
      ],
      enrich: enrichRequestPeople,
      record: requestRecord(kind),
      actions: staffRequestActions(kind, canEdit: canEdit),
    );
  }
}

class StaffComplaintsPage extends StatelessWidget {
  const StaffComplaintsPage({super.key, this.canChangeStatus = true});

  final bool canChangeStatus;

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Complaints',
      subtitle: 'Review what clients and collectors reported.',
      client: collectionDioProvider,
      path: '/admin/complaints',
      filters: const [
        FilterSpec(name: 'status', label: 'Status', options: complaintStatusChoices),
        FilterSpec(name: 'category', label: 'Category', options: complaintCategoryChoices),
        FilterSpec(name: 'collectionRequestId', label: 'Request id'),
      ],
      record: complaintRecord(showPerson: true),
      enrich: (ref, rows) => addPeopleDetails(ref, rows, const ['reporterId']),
      actions: [
        if (canChangeStatus)
          RowAction(
            label: 'Move to review',
            icon: Icons.manage_search,
            method: 'PUT',
            path: (row) => '/admin/complaints/${row['id']}/status',
            fixedQuery: (_) => {'status': 'IN_REVIEW'},
            visible: (row) => (row['status'] ?? '') == 'OPEN',
            successMessage: 'Moved to review',
          ),
        RowAction(
          label: 'Resolve',
          icon: Icons.verified_outlined,
          method: 'PUT',
          path: (row) => '/complaints/${row['id']}/resolve',
          confirm: 'Mark this complaint as resolved?',
          visible: (row) => (row['status'] ?? '') != 'RESOLVED',
          successMessage: 'Complaint resolved',
        ),
      ],
    );
  }
}

class StaffUsersPage extends StatelessWidget {
  const StaffUsersPage({super.key, this.canManage = false});

  /// Admins also get switches for activating and verifying accounts.
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: canManage ? 'Users' : 'Customers',
      subtitle: canManage
          ? 'Everyone on the platform. Switch accounts on or off.'
          : 'Look up a customer by name, email or role.',
      client: collectionDioProvider,
      path: '/admin/users',
      filters: const [
        FilterSpec(name: 'q', label: 'Search'),
        FilterSpec(
          name: 'role',
          label: 'Role',
          options: [
            Choice('CLIENT', 'Client'),
            Choice('COLLECTOR', 'Collector'),
            Choice('OPERATIONS', 'Operations'),
            Choice('FINANCE', 'Finance'),
            Choice('SUPPORT', 'Support'),
            Choice('ADMIN', 'Admin'),
          ],
        ),
        FilterSpec(
          name: 'active',
          label: 'State',
          options: [Choice('true', 'Active'), Choice('false', 'Switched off')],
        ),
      ],
      record: RecordSpec(
        icon: Icons.person_outline,
        avatarUserId: (row) => (row['id'] ?? '').toString(),
        openOnTap: true,
        onOpen: (context, row) {
          final id = (row['id'] ?? '').toString();
          if (id.isNotEmpty) showProfileCard(context, id);
        },
        title: (row) => (row['name'] ?? row['username'] ?? row['email'] ?? 'User').toString(),
        subtitle: (row) => (row['email'] ?? '').toString(),
        fields: [
          FieldSpec.key('Role', 'role'),
          FieldSpec.key('Phone', 'phoneNumber'),
          FieldSpec('State', (row) => row['archived'] == true
              ? 'Archived'
              : (row['active'] == true ? 'Active' : 'Switched off')),
        ],
      ),
      actions: canManage
          ? [
              RowAction(
                label: 'Switch off',
                icon: Icons.pause_circle_outline,
                method: 'PUT',
                danger: true,
                client: usersDioProvider,
                path: (row) => '/${row['id']}/deactivate',
                confirm: 'Switch this account off? They will not be able to sign in.',
                visible: (row) => row['active'] == true,
                successMessage: 'Account switched off',
              ),
              RowAction(
                label: 'Switch on',
                icon: Icons.play_circle_outline,
                method: 'PUT',
                client: usersDioProvider,
                path: (row) => '/${row['id']}/activate',
                visible: (row) => row['active'] != true,
                successMessage: 'Account switched on',
              ),
              RowAction(
                label: 'Verify',
                icon: Icons.verified_user_outlined,
                method: 'PUT',
                client: usersDioProvider,
                path: (row) => '/${row['id']}/verify',
                successMessage: 'Account verified',
              ),
            ]
          : const [],
    );
  }
}

class StaffSchedulesPage extends StatelessWidget {
  const StaffSchedulesPage({super.key, this.canEdit = true});

  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Repeating pickups',
      subtitle: 'Every client schedule on the platform.',
      client: collectionDioProvider,
      path: '/admin/schedules',
      filters: const [
        FilterSpec(name: 'clientId', label: 'Client id'),
        FilterSpec(
          name: 'active',
          label: 'State',
          options: [Choice('true', 'Active'), Choice('false', 'Paused')],
        ),
      ],
      record: RecordSpec(
        icon: Icons.event_repeat_outlined,
        title: (row) =>
            '${prettyEnum((row['frequency'] ?? '').toString())} on ${prettyEnum((row['dayOfWeek'] ?? '').toString())}',
        subtitle: (row) => 'Around ${displayValue(row['preferredTime'])}',
        fields: [
          FieldSpec('Waste', (row) {
            final types = row['wasteTypes'];
            return types is List ? types.map((t) => prettyEnum(t.toString())).join(', ') : '';
          }),
          FieldSpec.key('Where', 'location'),
          FieldSpec('State', (row) => row['active'] == true ? 'Active' : 'Paused'),
        ],
      ),
      actions: canEdit
          ? [
              RowAction(
                label: 'Pause',
                icon: Icons.pause_circle_outline,
                method: 'PUT',
                path: (row) => '/admin/schedules/${row['id']}/active',
                fixedQuery: (_) => {'active': false},
                visible: (row) => row['active'] == true,
                successMessage: 'Schedule paused',
              ),
              RowAction(
                label: 'Resume',
                icon: Icons.play_circle_outline,
                method: 'PUT',
                path: (row) => '/admin/schedules/${row['id']}/active',
                fixedQuery: (_) => {'active': true},
                visible: (row) => row['active'] != true,
                successMessage: 'Schedule resumed',
              ),
              RowAction(
                label: 'Delete',
                icon: Icons.delete_outline,
                method: 'DELETE',
                danger: true,
                path: (row) => '/admin/schedules/${row['id']}',
                confirm: 'Delete this schedule for good?',
                successMessage: 'Schedule deleted',
              ),
            ]
          : const [],
    );
  }
}

class StaffRatingsPage extends StatelessWidget {
  const StaffRatingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Ratings',
      subtitle: 'Reviews clients left for collectors. Remove abusive ones.',
      client: collectionDioProvider,
      path: '/admin/ratings',
      filters: const [
        FilterSpec(name: 'collectorId', label: 'Collector id'),
        FilterSpec(
          name: 'maxScore',
          label: 'Up to (stars)',
          options: [
            Choice('1', '1 star'),
            Choice('2', '2 stars'),
            Choice('3', '3 stars'),
            Choice('4', '4 stars'),
          ],
        ),
      ],
      record: RecordSpec(
        icon: Icons.star_outline,
        title: (row) => '${asInt(row['score'])} of 5',
        subtitle: (row) => displayValue(row['createdAt']),
        fields: [
          FieldSpec.key('Comment', 'comment'),
          FieldSpec.user('Collector', 'collectorId'),
          FieldSpec.user('Reviewer', 'reviewerId'),
          FieldSpec.key('Request', 'collectionRequestId'),
        ],
      ),
      actions: [
        RowAction(
          label: 'Delete',
          icon: Icons.delete_outline,
          method: 'DELETE',
          danger: true,
          path: (row) => '/admin/ratings/${row['id']}',
          confirm: 'Delete this rating?',
          successMessage: 'Rating deleted',
        ),
      ],
    );
  }
}
