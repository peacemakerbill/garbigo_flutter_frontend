import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/profile_card.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/pages/forms.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/widgets/async_page.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

String _upper(dynamic value) => (value ?? '').toString().toUpperCase();

int _countWhere(List<Json> rows, bool Function(Json row) test) =>
    rows.where(test).length;

Future<Json> _walletSummary(WidgetRef ref) async {
  final body = await tryRequest(ref, walletDioProvider, '/wallet');
  if (body == null) return <String, dynamic>{};
  return asJson(body);
}

List<Json> _newestFirst(List<Json> rows) {
  final sorted = [...rows];
  sorted.sort((a, b) =>
      (b['createdAt'] ?? '').toString().compareTo((a['createdAt'] ?? '').toString()));
  return sorted;
}

Widget _quickAction(
  BuildContext context, {
  required IconData icon,
  required String label,
  required VoidCallback onTap,
}) {
  final p = context.palette;
  return Panel(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    onTap: onTap,
    child: Row(
      children: [
        Icon(icon, color: p.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
          ),
        ),
        Icon(Icons.chevron_right, color: p.textMuted),
      ],
    ),
  );
}

Widget _recentList(BuildContext context, List<Json> rows, {String title = 'Latest activity'}) {
  final p = context.palette;
  if (rows.isEmpty) return const SizedBox.shrink();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionLabel(title),
      Panel(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        child: Column(
          children: [
            for (final row in rows.take(5))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  row['tankVolumeLiters'] != null
                      ? Icons.water_drop_outlined
                      : Icons.delete_outline,
                  color: p.primary,
                ),
                title: Text(
                  row['tankVolumeLiters'] != null
                      ? 'Septic service'
                      : '${prettyEnum((row['wasteType'] ?? 'GENERAL').toString())} pickup',
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  displayValue(row['scheduledAt']),
                  style: TextStyle(color: p.textMuted),
                ),
                trailing: StatusBadge(status: _upper(row['status'])),
              ),
          ],
        ),
      ),
    ],
  );
}


class ClientOverviewPage extends StatelessWidget {
  const ClientOverviewPage({super.key, required this.shell, required this.destinations});

  final ShellController shell;

  /// Indexes of the destinations this page links to.
  final ({int request, int mine, int collectors, int apply}) destinations;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Welcome back',
      subtitle: 'Your pickups, payments and collectors at a glance.',
      load: (ref) async {
        final dio = ref.read(collectionDioProvider);
        final results = await Future.wait<dynamic>([
          sendRequest(dio, 'GET', '/collections/mine', query: {'size': 50}),
          sendRequest(dio, 'GET', '/sewage-requests/mine', query: {'size': 50})
              .catchError((_) => null),
          _walletSummary(ref),
        ]);
        return {
          'pickups': extractItems(results[0]),
          'sewage': results[1] == null ? <Json>[] : extractItems(results[1]),
          'wallet': results[2],
        };
      },
      builder: (context, data) {
        final all = _newestFirst([
          ...(data['pickups'] as List<Json>),
          ...(data['sewage'] as List<Json>),
        ]);
        final wallet = data['wallet'] as Json;
        const activeStates = ['PENDING', 'ASSIGNED', 'ACCEPTED', 'IN_PROGRESS'];
        final active = _countWhere(all, (r) => activeStates.contains(_upper(r['status'])));
        final done = _countWhere(all, (r) => _upper(r['status']) == 'COMPLETED');
        final toPay = _countWhere(
          all,
          (r) =>
              r['collectorId'] != null &&
              r['quotedPrice'] != null &&
              const ['UNPAID', 'FAILED'].contains(_upper(r['paymentStatus'])) &&
              _upper(r['status']) != 'CANCELLED',
        );
        final balance = wallet['balance'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdaptiveGrid(
              minTileWidth: 230,
              children: [
                StatTile(
                  label: 'Active requests',
                  value: '$active',
                  icon: Icons.local_shipping_outlined,
                ),
                StatTile(
                  label: 'Completed',
                  value: '$done',
                  icon: Icons.task_alt_outlined,
                  tone: context.palette.success,
                ),
                StatTile(
                  label: 'Waiting for payment',
                  value: '$toPay',
                  icon: Icons.payments_outlined,
                  tone: context.palette.warning,
                ),
                StatTile(
                  label: 'Wallet balance',
                  value: balance == null
                      ? 'No wallet'
                      : money(balance, (wallet['currency'] ?? 'USD').toString()),
                  icon: Icons.account_balance_wallet_outlined,
                  tone: context.palette.secondary,
                ),
              ],
            ),
            const SectionLabel('Quick actions'),
            AdaptiveGrid(
              minTileWidth: 260,
              children: [
                _quickAction(
                  context,
                  icon: Icons.add_circle_outline,
                  label: 'Request a pickup',
                  onTap: () => shell.goTo(destinations.request),
                ),
                _quickAction(
                  context,
                  icon: Icons.people_alt_outlined,
                  label: 'Find a collector',
                  onTap: () => shell.goTo(destinations.collectors),
                ),
                _quickAction(
                  context,
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Top up wallet',
                  onTap: () => openWallet(context),
                ),
                _quickAction(
                  context,
                  icon: Icons.local_shipping_outlined,
                  label: 'Become a collector',
                  onTap: () => shell.goTo(destinations.apply),
                ),
              ],
            ),
            if (toPay > 0) ...[
              const SizedBox(height: 14),
              InfoBanner(
                message:
                    '$toPay request${toPay == 1 ? '' : 's'} ready to pay. Open Garbage pickup or Septic service and choose Pay from wallet.',
                icon: Icons.payments_outlined,
                tone: context.palette.warning,
              ),
            ],
            _recentList(context, all),
          ],
        );
      },
    );
  }
}

class MyRequestsPage extends StatelessWidget {
  const MyRequestsPage({super.key, required this.kind, this.listKey});

  final RequestKind kind;

  /// Lets the page that holds this list reload it, for example right after a new request was made.
  final GlobalKey<ResourceListViewState>? listKey;

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      key: listKey ?? ValueKey('mine-${kind.path}'),
      title: 'My ${kind.plural.toLowerCase()}',
      subtitle: 'Track each request and take the next step.',
      client: collectionDioProvider,
      path: '/${kind.path}/mine',
      filters: const [
        FilterSpec(name: 'status', label: 'Status', options: requestStatusChoices),
      ],
      record: requestRecord(kind),
      actions: clientRequestActions(kind),
      emptyTitle: 'No ${kind.plural.toLowerCase()} yet',
      emptyMessage: 'Request one and it will show up here.',
    );
  }
}

class CollectorsPage extends StatelessWidget {
  const CollectorsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Collectors',
      subtitle: 'Everyone is listed. Type a name, username, email or phone to narrow it, and open a profile to follow, '
          'like or review. Assign one from your garbage pickups or septic services.',
      client: collectionDioProvider,
      path: '/collectors',
      paged: false,
      emptyTitle: 'No collectors available',
      emptyMessage: 'Collectors appear once they have joined and been verified.',
      // The collection service only sends a name and email, so each collector's username, phone and picture come from
      // their profile, which also lets the search find them by those.
      enrich: (ref, rows) => addPeopleDetails(ref, rows, const ['id']),
      record: RecordSpec(
        icon: Icons.person_outline,
        avatarUserId: (row) => (row['id'] ?? '').toString(),
        title: (row) => (row['name'] ?? row['email'] ?? 'Collector').toString(),
        fields: [
          FieldSpec('Rating', (row) {
            final avg = row['averageRating'];
            if (avg == null) return 'Not rated yet';
            return '${asDouble(avg).toStringAsFixed(1)} of 5 (${row['ratingCount'] ?? 0})';
          }),
          FieldSpec('Distance', (row) => row['distanceKm'] == null
              ? ''
              : '${asDouble(row['distanceKm']).toStringAsFixed(1)} km'),
        ],
        onOpen: (context, row) {
          final id = (row['id'] ?? '').toString();
          if (id.isNotEmpty) showProfileCard(context, id);
        },
      ),
    );
  }
}

class SchedulesPage extends ConsumerStatefulWidget {
  const SchedulesPage({super.key});

  @override
  ConsumerState<SchedulesPage> createState() => _SchedulesPageState();
}

class _SchedulesPageState extends ConsumerState<SchedulesPage> {
  final GlobalKey<ResourceListViewState> _list = GlobalKey<ResourceListViewState>();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ResourceListView(
      key: _list,
      title: 'Repeating pickups',
      subtitle: 'Set it once and a request is created for you each time.',
      client: collectionDioProvider,
      path: '/schedules/mine',
      paged: false,
      emptyTitle: 'No schedules yet',
      emptyMessage: 'Create one for a regular weekly collection.',
      headerButtons: [
        FilledButton.icon(
          onPressed: () async {
            final created = await showScheduleDialog(context, ref);
            if (created) await _list.currentState?.reload();
          },
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
          ),
          icon: const Icon(Icons.add),
          label: const Text('New'),
        ),
      ],
      record: scheduleRecord(),
      actions: [
        RowAction(
          label: 'Delete',
          icon: Icons.delete_outline,
          method: 'DELETE',
          danger: true,
          path: (row) => '/schedules/${row['id']}',
          confirm: 'Delete this repeating pickup?',
          successMessage: 'Schedule deleted',
        ),
      ],
    );
  }
}

RecordSpec scheduleRecord() {
  return RecordSpec(
    icon: Icons.event_repeat_outlined,
    title: (row) =>
        '${prettyEnum((row['frequency'] ?? '').toString())} on ${prettyEnum((row['dayOfWeek'] ?? '').toString())}',
    subtitle: (row) => 'Around ${displayValue(row['preferredTime'])}',
    badgeKeys: const [],
    fields: [
      FieldSpec('Waste', (row) {
        final types = row['wasteTypes'];
        if (types is List) {
          return types.map((t) => prettyEnum(t.toString())).join(', ');
        }
        return '';
      }),
      FieldSpec.key('Where', 'location'),
      FieldSpec('Status', (row) => row['active'] == true ? 'Active' : 'Paused'),
      FieldSpec.user('Client', 'clientId'),
    ],
  );
}

class SavedPlacesPage extends StatelessWidget {
  const SavedPlacesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      title: 'Saved places',
      subtitle: 'Places you use often. Save one while requesting a pickup.',
      client: collectionDioProvider,
      path: '/saved-locations/mine',
      paged: false,
      emptyTitle: 'No saved places',
      emptyMessage: 'Tick "Save this place" when you request a pickup.',
      record: RecordSpec(
        icon: Icons.place_outlined,
        title: (row) => (row['label'] ?? 'Place').toString(),
        subtitle: (row) => displayValue(row['location']),
        fields: [
          FieldSpec('Landmark', (row) =>
              ((row['location'] is Map ? row['location']['landmark'] : null) ?? '').toString()),
        ],
      ),
      actions: [
        RowAction(
          label: 'Remove',
          icon: Icons.delete_outline,
          method: 'DELETE',
          danger: true,
          path: (row) => '/saved-locations/${row['id']}',
          confirm: 'Remove this saved place?',
          successMessage: 'Place removed',
        ),
      ],
    );
  }
}

class MyComplaintsPage extends ConsumerStatefulWidget {
  const MyComplaintsPage({super.key});

  @override
  ConsumerState<MyComplaintsPage> createState() => _MyComplaintsPageState();
}

class _MyComplaintsPageState extends ConsumerState<MyComplaintsPage> {
  final GlobalKey<ResourceListViewState> _list = GlobalKey<ResourceListViewState>();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ResourceListView(
      key: _list,
      title: 'My complaints',
      subtitle: 'Support reviews every complaint and marks it resolved.',
      client: collectionDioProvider,
      path: '/complaints/mine',
      emptyTitle: 'No complaints',
      emptyMessage: 'Good news. Use "Report a problem" on a request if something goes wrong.',
      headerButtons: [
        OutlinedButton.icon(
          onPressed: () async {
            final filed = await showComplaintDialog(context, ref);
            if (filed) await _list.currentState?.reload();
          },
          style: OutlinedButton.styleFrom(foregroundColor: p.primary),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('File'),
        ),
      ],
      record: complaintRecord(),
    );
  }
}


class CollectorOverviewPage extends StatelessWidget {
  const CollectorOverviewPage({super.key, required this.shell, required this.jobsIndex});

  final ShellController shell;
  final int jobsIndex;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Your day',
      subtitle: 'Jobs assigned to you and what is waiting for an answer.',
      load: (ref) async {
        final dio = ref.read(collectionDioProvider);
        final results = await Future.wait<dynamic>([
          sendRequest(dio, 'GET', '/collections/assigned', query: {'size': 50}),
          sendRequest(dio, 'GET', '/sewage-requests/assigned', query: {'size': 50})
              .catchError((_) => null),
          _walletSummary(ref),
        ]);
        return {
          'pickups': extractItems(results[0]),
          'sewage': results[1] == null ? <Json>[] : extractItems(results[1]),
          'wallet': results[2],
        };
      },
      builder: (context, data) {
        final jobs = [
          ...(data['pickups'] as List<Json>),
          ...(data['sewage'] as List<Json>),
        ];
        final wallet = data['wallet'] as Json;
        final offers = _countWhere(jobs, (r) => _upper(r['status']) == 'ASSIGNED');
        final active = _countWhere(
          jobs,
          (r) => const ['ACCEPTED', 'IN_PROGRESS'].contains(_upper(r['status'])),
        );
        final done = _countWhere(jobs, (r) => _upper(r['status']) == 'COMPLETED');
        final earned = jobs
            .where((r) => _upper(r['paymentStatus']) == 'PAID')
            .fold<double>(0, (sum, r) => sum + asDouble(r['quotedPrice']));
        final upcoming = _newestFirst(
          jobs.where((r) => !const ['COMPLETED', 'CANCELLED'].contains(_upper(r['status']))).toList(),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdaptiveGrid(
              minTileWidth: 230,
              children: [
                StatTile(
                  label: 'Waiting for your answer',
                  value: '$offers',
                  icon: Icons.mark_email_unread_outlined,
                  tone: context.palette.warning,
                ),
                StatTile(
                  label: 'In progress',
                  value: '$active',
                  icon: Icons.local_shipping_outlined,
                ),
                StatTile(
                  label: 'Completed',
                  value: '$done',
                  icon: Icons.task_alt_outlined,
                  tone: context.palette.success,
                ),
                StatTile(
                  label: 'Paid out so far',
                  value: money(earned),
                  caption: wallet['balance'] == null
                      ? null
                      : 'Wallet ${money(wallet['balance'], (wallet['currency'] ?? 'USD').toString())}',
                  icon: Icons.savings_outlined,
                  tone: context.palette.secondary,
                ),
              ],
            ),
            const SectionLabel('Quick actions'),
            AdaptiveGrid(
              minTileWidth: 260,
              children: [
                _quickAction(
                  context,
                  icon: Icons.assignment_outlined,
                  label: 'Open my jobs',
                  onTap: () => shell.goTo(jobsIndex),
                ),
                _quickAction(
                  context,
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Open wallet',
                  onTap: () => openWallet(context),
                ),
              ],
            ),
            if (offers > 0) ...[
              const SizedBox(height: 14),
              InfoBanner(
                message:
                    '$offers new job${offers == 1 ? '' : 's'} waiting. Accept or decline from "My jobs".',
                icon: Icons.notifications_active_outlined,
                tone: context.palette.warning,
              ),
            ],
            _recentList(context, upcoming, title: 'Up next'),
          ],
        );
      },
    );
  }
}

class AssignedJobsPage extends StatelessWidget {
  const AssignedJobsPage({super.key, required this.kind});

  final RequestKind kind;

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      key: ValueKey('assigned-${kind.path}'),
      title: 'My ${kind.plural.toLowerCase()}',
      subtitle: 'Accept the jobs you want, start them and mark them complete.',
      client: collectionDioProvider,
      path: '/${kind.path}/assigned',
      filters: const [
        FilterSpec(name: 'status', label: 'Status', options: requestStatusChoices),
      ],
      record: requestRecord(kind),
      actions: collectorRequestActions(kind),
      emptyTitle: 'No jobs assigned',
      emptyMessage: 'Clients choose a collector. New offers appear here.',
    );
  }
}

class NearbyJobsPage extends StatelessWidget {
  const NearbyJobsPage({super.key, required this.kind});

  final RequestKind kind;

  @override
  Widget build(BuildContext context) {
    return ResourceListView(
      key: ValueKey('nearby-${kind.path}'),
      title: 'Open ${kind.plural.toLowerCase()} nearby',
      subtitle: 'Requests still waiting for a collector. Clients choose who they hire.',
      client: collectionDioProvider,
      path: '/${kind.path}/nearby',
      paged: false,
      filters: const [
        FilterSpec(name: 'lat', label: 'Latitude', initial: '-1.2921', numeric: true),
        FilterSpec(name: 'lng', label: 'Longitude', initial: '36.8219', numeric: true),
        FilterSpec(name: 'radiusKm', label: 'Radius (km)', initial: '10', numeric: true),
      ],
      record: requestRecord(kind),
      emptyTitle: 'Nothing open nearby',
      emptyMessage: 'Try a larger radius.',
    );
  }
}
