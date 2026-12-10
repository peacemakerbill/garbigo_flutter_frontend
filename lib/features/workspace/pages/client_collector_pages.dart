import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/profile_card.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/pages/forms.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/widgets/async_page.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';
import 'package:garbigo_frontend/features/workspace/widgets/home_widgets.dart';
import 'package:garbigo_frontend/features/workspace/widgets/payment_notice.dart';
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

String _upper(dynamic value) => (value ?? '').toString().toUpperCase();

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

class ClientOverviewPage extends StatelessWidget {
  const ClientOverviewPage({super.key, required this.shell, required this.destinations});

  final ShellController shell;

  /// Indexes of the destinations this page links to.
  final ({
    int request,
    int mine,
    int collectors,
    int apply,
    int septic,
    int schedules,
    int places,
    int complaints,
    int messenger,
  }) destinations;

  static const _activeStates = ['PENDING', 'ASSIGNED', 'ACCEPTED', 'IN_PROGRESS'];

  bool _isSeptic(Json row) => row['tankVolumeLiters'] != null;

  void _openRow(Json row) => shell.goTo(_isSeptic(row) ? destinations.septic : destinations.mine);

  DateTime? _when(Json row) => DateTime.tryParse((row['scheduledAt'] ?? '').toString());

  /// The request that happens next: the soonest one still ahead, or the newest open one when none has a usable date.
  Json? _nextUp(List<Json> all) {
    final open = all.where((r) => _activeStates.contains(_upper(r['status']))).toList();
    if (open.isEmpty) return null;
    open.sort((a, b) {
      final x = _when(a);
      final y = _when(b);
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    });
    final cutoff = DateTime.now().subtract(const Duration(hours: 6));
    for (final row in open) {
      final when = _when(row);
      if (when != null && when.isAfter(cutoff)) return row;
    }
    return open.first;
  }

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      title: 'Home',
      subtitle: 'Your pickups, payments and collectors at a glance.',
      load: (ref) async {
        final dio = ref.read(collectionDioProvider);
        final results = await Future.wait<dynamic>([
          sendRequest(dio, 'GET', '/collections/mine', query: {'size': 50}),
          sendRequest(dio, 'GET', '/sewage-requests/mine', query: {'size': 50})
              .catchError((_) => null),
          _walletSummary(ref),
          tryRequest(ref, collectionDioProvider, '/complaints/mine', query: {'size': 50}),
          tryRequest(ref, collectionDioProvider, '/schedules/mine'),
          tryRequest(ref, collectionDioProvider, '/saved-locations/mine'),
          tryRequest(ref, walletDioProvider, '/transactions/history'),
        ]);
        final rows = _newestFirst([
          ...extractItems(results[0]),
          if (results[1] != null) ...extractItems(results[1]),
        ]);
        // The collector on each recent request is looked up once, so the rows can show their picture and name.
        final head = await addPeopleDetails(ref, rows.take(40).toList(), const ['collectorId']);
        return {
          'all': [...head, ...rows.skip(40)],
          'wallet': results[2],
          'complaints': results[3] == null ? <Json>[] : extractItems(results[3]),
          'schedules': results[4] == null ? <Json>[] : extractItems(results[4]),
          'places': results[5] == null ? <Json>[] : extractItems(results[5]),
          'transactions': results[6] == null ? <Json>[] : _newestFirst(extractItems(results[6])),
        };
      },
      builder: (context, data) {
        final p = context.palette;
        final all = data['all'] as List<Json>;
        final wallet = data['wallet'] as Json;
        final complaints = data['complaints'] as List<Json>;
        final schedules = data['schedules'] as List<Json>;
        final places = data['places'] as List<Json>;
        final transactions = data['transactions'] as List<Json>;

        final active = all.where((r) => _activeStates.contains(_upper(r['status']))).toList();
        final done = all.where((r) => _upper(r['status']) == 'COMPLETED').toList();
        final toPayRows = all
            .where((r) =>
                r['collectorId'] != null &&
                r['quotedPrice'] != null &&
                const ['UNPAID', 'FAILED'].contains(_upper(r['paymentStatus'])) &&
                _upper(r['status']) != 'CANCELLED')
            .toList();
        final toPayTotal = toPayRows.fold<double>(0, (sum, r) => sum + asDouble(r['quotedPrice']));
        final septicCount = all.where(_isSeptic).length;
        final pickupCount = all.length - septicCount;
        final openComplaints = complaints
            .where((c) => !const ['RESOLVED', 'CLOSED', 'REJECTED'].contains(_upper(c['status'])))
            .length;
        final paidTotal = all
            .where((r) => _upper(r['paymentStatus']) == 'PAID')
            .fold<double>(0, (sum, r) => sum + asDouble(r['quotedPrice']));
        final litres = done
            .where(_isSeptic)
            .fold<double>(0, (sum, r) => sum + asDouble(r['tankVolumeLiters']));
        final collectors = peopleFromRows(all, 'collectorId');
        final collectorCount = all.map((r) => (r['collectorId'] ?? '').toString()).where((id) => id.isNotEmpty).toSet().length;
        final next = _nextUp(all);
        final balance = wallet['balance'];
        final currency = (wallet['currency'] ?? 'USD').toString();
        final walletText = balance == null ? 'No wallet' : money(balance, currency);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeHero(
              facts: [
                HeroFact(Icons.local_shipping_outlined, '${active.length} active request${active.length == 1 ? '' : 's'}'),
                if (toPayRows.isNotEmpty)
                  HeroFact(Icons.payments_outlined, '${toPayRows.length} to pay, ${money(toPayTotal)}'),
                HeroFact(Icons.account_balance_wallet_outlined, walletText),
                if (openComplaints > 0)
                  HeroFact(Icons.flag_outlined, '$openComplaints open complaint${openComplaints == 1 ? '' : 's'}'),
              ],
              actions: [
                HeroAction(Icons.add_circle_outline, 'Request a pickup', () => shell.goTo(destinations.request), filled: true),
                HeroAction(Icons.chat_bubble_outline, 'Messages', () => shell.goTo(destinations.messenger)),
              ],
            ),
            const SizedBox(height: 14),
            AdaptiveGrid(
              minTileWidth: 230,
              children: [
                StatTile(
                  label: 'Active requests',
                  value: '${active.length}',
                  caption: '$pickupCount pickups, $septicCount septic in total',
                  icon: Icons.local_shipping_outlined,
                  onTap: () => shell.goTo(destinations.mine),
                ),
                StatTile(
                  label: 'Completed',
                  value: '${done.length}',
                  caption: 'Spent ${money(paidTotal)}',
                  icon: Icons.task_alt_outlined,
                  tone: p.success,
                  onTap: () => shell.goTo(destinations.mine),
                ),
                StatTile(
                  label: 'Waiting for payment',
                  value: '${toPayRows.length}',
                  caption: toPayRows.isEmpty ? 'All paid up' : money(toPayTotal),
                  icon: Icons.payments_outlined,
                  tone: p.warning,
                  onTap: () => shell.goTo(destinations.mine),
                ),
                StatTile(
                  label: 'Wallet balance',
                  value: walletText,
                  caption: transactions.isEmpty ? 'Tap to open' : '${transactions.length} transactions',
                  icon: Icons.account_balance_wallet_outlined,
                  tone: p.secondary,
                  onTap: () => openWallet(context),
                ),
                StatTile(
                  label: 'Septic services',
                  value: '$septicCount',
                  caption: litres > 0 ? '${litres.toStringAsFixed(0)} litres emptied' : 'Book a tank service',
                  icon: Icons.water_drop_outlined,
                  tone: p.tertiary,
                  onTap: () => shell.goTo(destinations.septic),
                ),
                StatTile(
                  label: 'Repeating pickups',
                  value: '${schedules.length}',
                  caption: schedules.isEmpty ? 'Set up a weekly pickup' : 'Created for you',
                  icon: Icons.event_repeat_outlined,
                  onTap: () => shell.goTo(destinations.schedules),
                ),
                StatTile(
                  label: 'Saved places',
                  value: '${places.length}',
                  caption: places.isEmpty ? 'Save your home or work' : 'Ready to pick',
                  icon: Icons.place_outlined,
                  onTap: () => shell.goTo(destinations.places),
                ),
                StatTile(
                  label: 'Open complaints',
                  value: '$openComplaints',
                  caption: complaints.isEmpty ? 'None filed' : '${complaints.length} filed',
                  icon: Icons.flag_outlined,
                  tone: openComplaints > 0 ? p.danger : p.textMuted,
                  onTap: () => shell.goTo(destinations.complaints),
                ),
              ],
            ),
            const SectionLabel('Quick actions'),
            AdaptiveGrid(
              minTileWidth: 260,
              equalHeight: true,
              children: [
                ActionCard(
                  icon: Icons.add_circle_outline,
                  label: 'Request a pickup',
                  caption: 'Garbage collected from your door',
                  onTap: () => shell.goTo(destinations.request),
                ),
                ActionCard(
                  icon: Icons.water_drop_outlined,
                  label: 'Book a septic service',
                  caption: 'Empty your tank',
                  tone: p.tertiary,
                  onTap: () => shell.goTo(destinations.septic),
                ),
                ActionCard(
                  icon: Icons.people_alt_outlined,
                  label: 'Find a collector',
                  caption: 'See ratings and profiles',
                  onTap: () => shell.goTo(destinations.collectors),
                ),
                ActionCard(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Top up wallet',
                  caption: 'M-Pesa, card, PayPal and more',
                  tone: p.secondary,
                  onTap: () => openWallet(context),
                ),
                ActionCard(
                  icon: Icons.event_repeat_outlined,
                  label: 'Repeating pickups',
                  caption: 'Set it once',
                  onTap: () => shell.goTo(destinations.schedules),
                ),
                ActionCard(
                  icon: Icons.place_outlined,
                  label: 'Saved places',
                  caption: 'Home, work and more',
                  onTap: () => shell.goTo(destinations.places),
                ),
                ActionCard(
                  icon: Icons.flag_outlined,
                  label: 'File a complaint',
                  caption: 'Tell us what went wrong',
                  tone: p.danger,
                  onTap: () => shell.goTo(destinations.complaints),
                ),
                ActionCard(
                  icon: Icons.local_shipping_outlined,
                  label: 'Become a collector',
                  caption: 'Earn with Garbigo',
                  tone: p.success,
                  onTap: () => shell.goTo(destinations.apply),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TwoUp(
              left: next == null
                  ? EmptyCard(
                      icon: Icons.event_available_outlined,
                      title: 'Nothing scheduled',
                      message: 'You have no open requests. Ask for a pickup and a collector will be matched to you.',
                      actionLabel: 'Request a pickup',
                      onAction: () => shell.goTo(destinations.request),
                    )
                  : _nextUpCard(context, next),
              right: HomeWalletCard(wallet: wallet, recent: transactions),
            ),
            if (toPayRows.isNotEmpty) ...[
              SectionLabel(
                'Ready to pay',
                trailing: seeAll(context, () => shell.goTo(destinations.mine)),
              ),
              InfoBanner(
                message:
                    '${toPayRows.length} request${toPayRows.length == 1 ? '' : 's'} ready to pay, ${money(toPayTotal)} in total. Open the request and choose Pay from wallet.',
                icon: Icons.payments_outlined,
                tone: p.warning,
              ),
              const SizedBox(height: 10),
              requestListCard(context, toPayRows.take(3).toList(), onOpen: _openRow),
            ],
            if (all.isNotEmpty) ...[
              SectionLabel(
                'Recent requests',
                trailing: seeAll(context, () => shell.goTo(destinations.mine)),
              ),
              requestListCard(context, all.take(6).toList(), onOpen: _openRow),
            ],
            if (collectors.isNotEmpty) ...[
              SectionLabel(
                'Your collectors',
                trailing: seeAll(context, () => shell.goTo(destinations.collectors), label: 'Find more'),
              ),
              PeopleStrip(people: collectors),
            ],
            const SectionLabel('Your Garbigo so far'),
            FactsCard(
              title: 'What you have done with Garbigo',
              onTap: () => shell.goTo(destinations.mine),
              facts: [
                ('${done.where((r) => !_isSeptic(r)).length}', 'Pickups done'),
                ('${done.where(_isSeptic).length}', 'Septic services done'),
                (litres.toStringAsFixed(0), 'Litres emptied'),
                ('$collectorCount', 'Collectors used'),
                (money(paidTotal), 'Paid so far'),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _nextUpCard(BuildContext context, Json row) {
    final p = context.palette;
    final septic = _isSeptic(row);
    final title = septic ? 'Septic service' : '${prettyEnum((row['wasteType'] ?? 'GENERAL').toString())} pickup';
    final when = displayValue(row['scheduledAt']);
    final where = displayValue(row['location']);
    final details = row['collectorIdDetails'];
    final who = details is Map ? Json.from(details) : const <String, dynamic>{};
    final collectorId = (row['collectorId'] ?? '').toString();
    return Panel(
      onTap: () => _openRow(row),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(11)),
                child: Icon(septic ? Icons.water_drop_outlined : Icons.event_available_outlined, color: p.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Next up', style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w600)),
              ),
              StatusBadge(status: _upper(row['status'])),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: p.textStrong,
              fontFamily: p.displayFont,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          if (when.isNotEmpty) _line(context, Icons.schedule, when),
          if (where.isNotEmpty) _line(context, Icons.place_outlined, where),
          if (row['quotedPrice'] != null)
            _line(
              context,
              Icons.sell_outlined,
              '${money(row['quotedPrice'], (row['currency'] ?? 'USD').toString())}  -  ${paymentLabel((row['paymentStatus'] ?? 'UNPAID').toString())}',
            ),
          const SizedBox(height: 10),
          Divider(height: 1, color: p.outline),
          const SizedBox(height: 10),
          if (who.isEmpty)
            Row(
              children: [
                Icon(Icons.hourglass_empty, size: 18, color: p.textMuted),
                const SizedBox(width: 8),
                Text('Waiting for a collector', style: TextStyle(color: p.textMuted)),
              ],
            )
          else
            InkWell(
              onTap: collectorId.isEmpty ? null : () => showProfileCard(context, collectorId),
              child: Row(
                children: [
                  PersonAvatar(name: (who['name'] ?? '').toString(), photo: (who['photo'] ?? '').toString(), radius: 17),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (who['name'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          [
                            if ((who['username'] ?? '').toString().isNotEmpty) '@${who['username']}',
                            if ((who['phone'] ?? '').toString().isNotEmpty) who['phone'].toString(),
                          ].join('   '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text('Your collector', style: TextStyle(color: p.primary, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: p.textMuted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: p.textStrong, fontSize: 13.5))),
        ],
      ),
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
      enrich: enrichRequestPeople,
      record: requestRecord(kind, audience: RequestAudience.client),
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
        openOnTap: true,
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
  const CollectorOverviewPage({
    super.key,
    required this.shell,
    required this.jobsIndex,
    this.routeIndex = 3,
    this.nearbyPickups = 4,
    this.nearbySeptic = 5,
    this.complaintsIndex = 6,
    this.messengerIndex = 7,
  });

  final ShellController shell;
  final int jobsIndex;
  final int routeIndex;
  final int nearbyPickups;
  final int nearbySeptic;
  final int complaintsIndex;
  final int messengerIndex;

  bool _isSeptic(Json row) => row['tankVolumeLiters'] != null;

  void _openJob(Json row) => shell.goTo(_isSeptic(row) ? jobsIndex + 1 : jobsIndex);

  DateTime? _when(Json row) => DateTime.tryParse((row['scheduledAt'] ?? '').toString());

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
          tryRequest(ref, walletDioProvider, '/transactions/history'),
        ]);
        final rows = _newestFirst([
          ...extractItems(results[0]),
          if (results[1] != null) ...extractItems(results[1]),
        ]);
        // The client on each recent job is looked up once, so the rows can show their picture and name.
        final head = await addPeopleDetails(ref, rows.take(40).toList(), const ['clientId']);
        return {
          'jobs': [...head, ...rows.skip(40)],
          'wallet': results[2],
          'transactions': results[3] == null ? <Json>[] : _newestFirst(extractItems(results[3])),
        };
      },
      builder: (context, data) {
        final p = context.palette;
        final jobs = data['jobs'] as List<Json>;
        final wallet = data['wallet'] as Json;
        final transactions = data['transactions'] as List<Json>;

        final offers = jobs.where((r) => _upper(r['status']) == 'ASSIGNED').toList();
        final active = jobs.where((r) => const ['ACCEPTED', 'IN_PROGRESS'].contains(_upper(r['status']))).toList();
        final done = jobs.where((r) => _upper(r['status']) == 'COMPLETED').toList();
        final earned = jobs
            .where((r) => _upper(r['paymentStatus']) == 'PAID')
            .fold<double>(0, (sum, r) => sum + asDouble(r['quotedPrice']));
        final waitingPay = done
            .where((r) => _upper(r['paymentStatus']) != 'PAID' && _upper(r['paymentStatus']) != 'REFUNDED')
            .fold<double>(0, (sum, r) => sum + asDouble(r['quotedPrice']));
        final septicJobs = jobs.where(_isSeptic).length;
        final pickupJobs = jobs.length - septicJobs;
        final clients = peopleFromRows(jobs, 'clientId', noun: 'job');
        final clientCount = jobs.map((r) => (r['clientId'] ?? '').toString()).where((id) => id.isNotEmpty).toSet().length;
        final upcoming = jobs.where((r) => !const ['COMPLETED', 'CANCELLED'].contains(_upper(r['status']))).toList()
          ..sort((a, b) {
            final x = _when(a);
            final y = _when(b);
            if (x == null && y == null) return 0;
            if (x == null) return 1;
            if (y == null) return -1;
            return x.compareTo(y);
          });
        final balance = wallet['balance'];
        final currency = (wallet['currency'] ?? 'USD').toString();
        final walletText = balance == null ? 'No wallet' : money(balance, currency);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeHero(
              facts: [
                HeroFact(Icons.mark_email_unread_outlined, '${offers.length} waiting for your answer'),
                HeroFact(Icons.local_shipping_outlined, '${active.length} in progress'),
                HeroFact(Icons.account_balance_wallet_outlined, walletText),
              ],
              actions: [
                HeroAction(Icons.assignment_outlined, 'Open my jobs', () => shell.goTo(jobsIndex), filled: true),
                HeroAction(Icons.travel_explore_outlined, 'Find jobs nearby', () => shell.goTo(nearbyPickups)),
              ],
            ),
            const SizedBox(height: 14),
            AdaptiveGrid(
              minTileWidth: 230,
              children: [
                StatTile(
                  label: 'Waiting for your answer',
                  value: '${offers.length}',
                  caption: offers.isEmpty ? 'No new offers' : 'Accept or decline',
                  icon: Icons.mark_email_unread_outlined,
                  tone: p.warning,
                  onTap: () => shell.goTo(jobsIndex),
                ),
                StatTile(
                  label: 'In progress',
                  value: '${active.length}',
                  caption: upcoming.isEmpty ? 'Nothing planned' : '${upcoming.length} open in total',
                  icon: Icons.local_shipping_outlined,
                  onTap: () => shell.goTo(jobsIndex),
                ),
                StatTile(
                  label: 'Completed',
                  value: '${done.length}',
                  caption: '$pickupJobs pickups, $septicJobs septic',
                  icon: Icons.task_alt_outlined,
                  tone: p.success,
                  onTap: () => shell.goTo(jobsIndex),
                ),
                StatTile(
                  label: 'Paid out so far',
                  value: money(earned),
                  caption: waitingPay > 0 ? '${money(waitingPay)} still to come' : 'Wallet $walletText',
                  icon: Icons.savings_outlined,
                  tone: p.secondary,
                  onTap: () => openWallet(context),
                ),
                StatTile(
                  label: 'Clients served',
                  value: '$clientCount',
                  caption: clients.isEmpty ? 'None yet' : 'Tap a client below',
                  icon: Icons.groups_outlined,
                  tone: p.tertiary,
                  onTap: () => shell.goTo(jobsIndex),
                ),
                StatTile(
                  label: 'Septic jobs',
                  value: '$septicJobs',
                  icon: Icons.water_drop_outlined,
                  onTap: () => shell.goTo(jobsIndex + 1),
                ),
                StatTile(
                  label: 'Open pickups nearby',
                  value: 'Browse',
                  caption: 'Claim work close to you',
                  icon: Icons.near_me_outlined,
                  onTap: () => shell.goTo(nearbyPickups),
                ),
                StatTile(
                  label: 'Route today',
                  value: 'Open',
                  caption: 'Stops in order',
                  icon: Icons.alt_route,
                  onTap: () => shell.goTo(routeIndex),
                ),
              ],
            ),
            if (offers.isNotEmpty) ...[
              SectionLabel(
                'New offers',
                trailing: seeAll(context, () => shell.goTo(jobsIndex), label: 'Answer them'),
              ),
              InfoBanner(
                message:
                    '${offers.length} new job${offers.length == 1 ? '' : 's'} waiting. Accept or decline from "Pickup jobs" or "Septic jobs".',
                icon: Icons.notifications_active_outlined,
                tone: p.warning,
              ),
              const SizedBox(height: 10),
              requestListCard(context, offers.take(4).toList(), personKey: 'clientId', onOpen: _openJob),
            ],
            SectionLabel(
              'Up next',
              trailing: seeAll(context, () => shell.goTo(jobsIndex)),
            ),
            if (upcoming.isEmpty)
              EmptyCard(
                icon: Icons.wb_sunny_outlined,
                title: 'Nothing planned',
                message: 'You have no open jobs. Look for open pickups close to you.',
                actionLabel: 'Find jobs nearby',
                onAction: () => shell.goTo(nearbyPickups),
              )
            else
              requestListCard(context, upcoming.take(5).toList(), personKey: 'clientId', onOpen: _openJob),
            const SizedBox(height: 14),
            TwoUp(
              left: FactsCard(
                title: 'Your earnings',
                onTap: () => openWallet(context),
                facts: [
                  (money(earned), 'Paid out'),
                  (money(waitingPay), 'Still to be paid'),
                  ('${done.length}', 'Jobs done'),
                  (done.isEmpty ? '-' : money(earned / done.length), 'Average per job'),
                ],
              ),
              right: HomeWalletCard(wallet: wallet, recent: transactions),
            ),
            if (clients.isNotEmpty) ...[
              const SectionLabel('Clients you serve'),
              PeopleStrip(people: clients),
            ],
            const SectionLabel('Quick actions'),
            AdaptiveGrid(
              minTileWidth: 260,
              equalHeight: true,
              children: [
                ActionCard(
                  icon: Icons.assignment_outlined,
                  label: 'Pickup jobs',
                  caption: 'Offers and jobs assigned to you',
                  onTap: () => shell.goTo(jobsIndex),
                ),
                ActionCard(
                  icon: Icons.water_drop_outlined,
                  label: 'Septic jobs',
                  caption: 'Tank services assigned to you',
                  tone: p.tertiary,
                  onTap: () => shell.goTo(jobsIndex + 1),
                ),
                ActionCard(
                  icon: Icons.near_me_outlined,
                  label: 'Open septic nearby',
                  caption: 'More work close to you',
                  onTap: () => shell.goTo(nearbySeptic),
                ),
                ActionCard(
                  icon: Icons.chat_bubble_outline,
                  label: 'Messenger',
                  caption: 'Talk to your clients',
                  tone: p.secondary,
                  onTap: () => shell.goTo(messengerIndex),
                ),
                ActionCard(
                  icon: Icons.flag_outlined,
                  label: 'Complaints',
                  caption: 'Reports about your jobs',
                  tone: p.danger,
                  onTap: () => shell.goTo(complaintsIndex),
                ),
                ActionCard(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Open wallet',
                  caption: 'Balance, payouts and history',
                  tone: p.secondary,
                  onTap: () => openWallet(context),
                ),
              ],
            ),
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
      enrich: enrichRequestPeople,
      record: requestRecord(kind, audience: RequestAudience.collector),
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
      enrich: enrichRequestPeople,
      record: requestRecord(kind),
      emptyTitle: 'Nothing open nearby',
      emptyMessage: 'Try a larger radius.',
    );
  }
}
