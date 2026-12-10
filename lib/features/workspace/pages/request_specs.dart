import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/maps/request_map_page.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/payment_notice.dart';
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// The collection service serves two request families with the same API shape.
class RequestKind {
  const RequestKind({
    required this.path,
    required this.adminPath,
    required this.label,
    required this.plural,
    required this.icon,
  });

  final String path;
  final String adminPath;
  final String label;
  final String plural;
  final IconData icon;

  bool get isSewage => path == 'sewage-requests';
}

const RequestKind pickupKind = RequestKind(
  path: 'collections',
  adminPath: 'collections',
  label: 'Garbage pickup',
  plural: 'Garbage pickups',
  icon: Icons.delete_outline,
);

const RequestKind sewageKind = RequestKind(
  path: 'sewage-requests',
  adminPath: 'sewage-requests',
  label: 'Septic service',
  plural: 'Septic services',
  icon: Icons.water_drop_outlined,
);

const List<Choice> requestStatusChoices = [
  Choice('PENDING', 'Pending'),
  Choice('ASSIGNED', 'Assigned'),
  Choice('ACCEPTED', 'Accepted'),
  Choice('IN_PROGRESS', 'In progress'),
  Choice('COMPLETED', 'Completed'),
  Choice('CANCELLED', 'Cancelled'),
  Choice('DISPUTED', 'Disputed'),
];

const List<Choice> paymentStatusChoices = [
  Choice('UNPAID', 'Unpaid'),
  Choice('PENDING', 'Pending'),
  Choice('PAID', 'Paid'),
  Choice('FAILED', 'Failed'),
  Choice('REFUNDED', 'Refunded'),
];

const List<Choice> wasteChoices = [
  Choice('GENERAL', 'General'),
  Choice('ORGANIC', 'Organic'),
  Choice('RECYCLABLE', 'Recyclable'),
  Choice('HAZARDOUS', 'Hazardous'),
  Choice('ELECTRONIC', 'Electronic'),
  Choice('BULK', 'Bulk'),
];

const List<Choice> complaintCategoryChoices = [
  Choice('MISSED_PICKUP', 'Missed pickup'),
  Choice('DAMAGE', 'Damage'),
  Choice('RUDE_BEHAVIOR', 'Rude behaviour'),
  Choice('BILLING', 'Billing'),
  Choice('OTHER', 'Other'),
];

const List<Choice> complaintStatusChoices = [
  Choice('OPEN', 'Open'),
  Choice('IN_REVIEW', 'In review'),
  Choice('RESOLVED', 'Resolved'),
];

bool _hasCollector(Json row) => (row['collectorId'] ?? '').toString().isNotEmpty;
String _status(Json row) => (row['status'] ?? '').toString().toUpperCase();
String _payment(Json row) => (row['paymentStatus'] ?? '').toString().toUpperCase();

/// Looks up the collector and the client on each request, so the list can be searched by their name, username, email or
/// phone and not only by an id. Each person is looked up once.
Future<List<Json>> enrichRequestPeople(WidgetRef ref, List<Json> rows) =>
    addPeopleDetails(ref, rows, const ['collectorId', 'clientId']);

RecordSpec requestRecord(RequestKind kind, {RequestAudience audience = RequestAudience.staff}) {
  return RecordSpec(
    icon: kind.icon,
    title: (row) {
      if (kind.isSewage) {
        final litres = row['tankVolumeLiters'];
        return litres == null
            ? 'Septic service'
            : 'Septic service - $litres L';
      }
      return '${prettyEnum((row['wasteType'] ?? 'GENERAL').toString())} pickup';
    },
    subtitle: (row) => 'Scheduled ${displayValue(row['scheduledAt'])}',
    badgeKeys: const ['status', 'paymentStatus'],
    badgeLabel: (key, row) => key == 'paymentStatus' ? paymentLabel((row[key] ?? '').toString()) : null,
    notice: (context, row, inDialog) => requestPaymentNotice(context, row, inDialog, audience),
    onOpen: (context, row) {
      if (requestPoint(row) == null) {
        Helpers.showToast('This request has no map location yet.', isError: true);
        return;
      }
      openRequestMap(context, row);
    },
    fields: [
      FieldSpec.key('Where', 'location'),
      if (kind.isSewage) FieldSpec.key('Urgency', 'urgency'),
      FieldSpec.money('Price', 'quotedPrice'),
      FieldSpec.user('Collector', 'collectorId'),
      FieldSpec.user('Client', 'clientId'),
      FieldSpec.key('Notes', 'notes'),
      FieldSpec.key('Access notes', 'accessNotes'),
      FieldSpec.key('Declined because', 'lastDeclineReason'),
      FieldSpec.key('Cancelled because', 'cancellationReason'),
      FieldSpec.key('Disputed because', 'disputeReason'),
      FieldSpec.key('Confirmed', 'confirmedAt'),
      FieldSpec.key('Reference', 'id'),
    ],
  );
}

Future<List<Choice>> loadCollectorChoices(WidgetRef ref) async {
  final body = await sendRequest(ref.read(collectionDioProvider), 'GET', '/collectors');
  // Each collector's username and phone come from their profile, so the list can be searched by them too.
  final rows = await addPeopleDetails(ref, extractItems(body), const ['id']);
  return rows.map((row) {
    final rating = row['averageRating'];
    final id = (row['id'] ?? '').toString();
    final email = (row['email'] ?? '').toString();
    final details = row['idDetails'];
    final who = details is Map ? Json.from(details) : const <String, dynamic>{};
    final username = (who['username'] ?? '').toString();
    return Choice(
      id,
      (row['name'] ?? row['email'] ?? 'Collector').toString(),
      subtitle: [
        if (username.isNotEmpty) '@$username',
        if (email.isNotEmpty) email,
        if (rating != null) '${asDouble(rating).toStringAsFixed(1)} stars',
      ].join('  -  '),
      photo: (who['photo'] ?? '').toString(),
      personId: id,
      keywords: [who['phone'], who['username'], who['email']].where((e) => e != null && e.toString().isNotEmpty).join(' '),
    );
  }).toList();
}

/// Adds each person's profile details to rows that only carry their id, so a search over the rows also finds a row by the
/// person's name, username, email or phone. For every key in [idKeys] the row gets `<key>Details`, a map with name,
/// username, email, phone and photo. People are looked up ten at a time and each is remembered, so a long list costs one
/// look up per person once.
Future<List<Json>> addPeopleDetails(WidgetRef ref, List<Json> rows, List<String> idKeys) async {
  final ids = <String>{
    for (final row in rows)
      for (final key in idKeys)
        if ((row[key] ?? '').toString().isNotEmpty) row[key].toString(),
  }.toList();
  if (ids.isEmpty) return rows;

  final cards = <String, PersonCard>{};
  for (var i = 0; i < ids.length; i += 10) {
    final batch = ids.skip(i).take(10);
    await Future.wait([
      for (final id in batch)
        ref.read(personCardProvider(id).future).then<void>((card) {
          if (card != null) cards[id] = card;
        }).catchError((Object _) {}),
    ]);
  }

  return [
    for (final row in rows)
      () {
        final copy = Json.from(row);
        for (final key in idKeys) {
          final card = cards[(row[key] ?? '').toString()];
          if (card == null) continue;
          copy['${key}Details'] = <String, dynamic>{
            'name': card.name,
            'username': card.username,
            'email': card.email,
            'phone': card.phone,
            'photo': card.photo ?? '',
          };
        }
        return copy;
      }(),
  ];
}

/// The person's own requests, garbage pickups and septic services together, as choices for something that is about one of
/// them, such as a complaint. Each choice shows when and what it was, where, its status and the collector with their
/// picture and username, and is found by any of those words and by the request id.
Future<List<Choice>> loadMyRequestChoices(WidgetRef ref) async {
  final dio = ref.read(collectionDioProvider);
  final results = await Future.wait<dynamic>([
    sendRequest(dio, 'GET', '/collections/mine', query: {'size': 100}).catchError((Object _) => null),
    sendRequest(dio, 'GET', '/sewage-requests/mine', query: {'size': 100}).catchError((Object _) => null),
  ]);
  final pickups = extractItems(results[0]);
  final septic = extractItems(results[1]);
  final rows = await addPeopleDetails(ref, [...pickups, ...septic], ['collectorId']);
  final septicIds = {for (final row in septic) (row['id'] ?? '').toString()};

  rows.sort((a, b) => (b['createdAt'] ?? '').toString().compareTo((a['createdAt'] ?? '').toString()));

  return [
    for (final row in rows)
      () {
        final id = (row['id'] ?? '').toString();
        final isSeptic = septicIds.contains(id);
        final collector = row['collectorIdDetails'];
        final who = collector is Map ? Json.from(collector) : const <String, dynamic>{};
        final location = row['location'];
        final where = location is Map
            ? [
                (location['locationName'] ?? '').toString(),
                (location['address'] ?? '').toString(),
                (location['city'] ?? '').toString(),
              ].where((e) => e.isNotEmpty).join(', ')
            : '';
        final kind = isSeptic ? 'Septic service' : '${prettyEnum((row['wasteType'] ?? 'GENERAL').toString())} garbage pickup';
        final status = prettyEnum((row['status'] ?? '').toString());
        final collectorName = (who['name'] ?? '').toString();
        final username = (who['username'] ?? '').toString();
        return Choice(
          id,
          '$kind  ·  ${displayValue(row['scheduledAt'])}',
          subtitle: [
            if (status.isNotEmpty) status,
            if (collectorName.isNotEmpty) 'Collector $collectorName${username.isEmpty ? '' : ' (@$username)'}' else 'No collector yet',
            if (where.isNotEmpty) where,
          ].join('  ·  '),
          personId: (row['collectorId'] ?? '').toString().isEmpty ? null : row['collectorId'].toString(),
          photo: (who['photo'] ?? '').toString(),
          keywords: [
            id,
            who['name'],
            who['username'],
            who['email'],
            who['phone'],
            row['notes'],
            row['accessNotes'],
            where,
            row['status'],
            row['wasteType'],
          ].where((e) => e != null && e.toString().isNotEmpty).join(' '),
        );
      }(),
  ];
}

/// Staff can read the cached user directory, which includes collectors.
Future<List<Choice>> loadCollectorChoicesForStaff(WidgetRef ref) async {
  final body = await sendRequest(
    ref.read(collectionDioProvider),
    'GET',
    '/admin/users',
    query: {'role': 'COLLECTOR', 'active': true, 'size': 100},
  );
  return extractItems(body).map((row) {
    final name = (row['name'] ?? row['username'] ?? row['email'] ?? 'Collector').toString();
    final id = (row['id'] ?? '').toString();
    final username = (row['username'] ?? '').toString();
    final email = (row['email'] ?? '').toString();
    return Choice(
      id,
      name,
      subtitle: [
        if (username.isNotEmpty) '@$username',
        if (email.isNotEmpty) email,
      ].join('  -  '),
      photo: (row['profilePictureUrl'] ?? '').toString(),
      personId: id,
    );
  }).toList();
}

/// What a client can do with their own request.
List<RowAction> clientRequestActions(RequestKind kind) {
  final base = '/${kind.path}';
  return [
    RowAction(
      label: 'Choose collector',
      labelFor: (row) => _hasCollector(row) ? 'Change collector' : 'Choose collector',
      icon: Icons.person_add_alt_1_outlined,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/assign',
      visible: (row) =>
          const ['PENDING', 'ASSIGNED'].contains(_status(row)),
      fields: const [
        PromptField(
          name: 'collectorId',
          label: 'Collector',
          kind: PromptKind.choice,
          loader: loadCollectorChoices,
        ),
      ],
      successMessage: 'Collector assigned',
    ),
    RowAction(
      label: 'Set price',
      icon: Icons.sell_outlined,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/quote',
      visible: (row) =>
          const ['PENDING', 'ASSIGNED', 'ACCEPTED'].contains(_status(row)) &&
          _payment(row) != 'PAID',
      fields: const [
        PromptField(name: 'quotedPrice', label: 'Price in USD', kind: PromptKind.number),
      ],
      successMessage: 'Price updated',
    ),
    RowAction(
      label: 'Pay from wallet',
      labelFor: (row) => _payment(row) == 'FAILED' ? 'Retry payment' : 'Pay from wallet',
      icon: Icons.account_balance_wallet_outlined,
      method: 'POST',
      path: (row) => '$base/${row['id']}/pay',
      confirm: 'Pay this request from your wallet balance? Make sure your wallet has enough money first.',
      onFailure: (context, error) => showPaymentFailedDialog(context, failureMessage(error)),
      visible: (row) =>
          row['collectorId'] != null &&
          row['quotedPrice'] != null &&
          const ['UNPAID', 'FAILED'].contains(_payment(row)) &&
          _status(row) != 'CANCELLED',
      successMessage: 'Payment sent',
    ),
    RowAction(
      label: 'Confirm done',
      icon: Icons.verified_outlined,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/confirm',
      confirm: 'Confirm the job was done? This cannot be disputed afterwards.',
      visible: (row) => _status(row) == 'COMPLETED' && row['confirmedAt'] == null,
      successMessage: 'Thanks, confirmed',
    ),
    RowAction(
      label: 'Dispute',
      icon: Icons.report_gmailerrorred_outlined,
      method: 'PUT',
      danger: true,
      path: (row) => '$base/${row['id']}/dispute',
      visible: (row) => _status(row) == 'COMPLETED' && row['confirmedAt'] == null,
      fields: const [
        PromptField(name: 'reason', label: 'What went wrong?', kind: PromptKind.multiline),
      ],
      successMessage: 'Dispute sent',
    ),
    RowAction(
      label: 'Rate collector',
      icon: Icons.star_outline,
      method: 'POST',
      path: (row) => '$base/${row['id']}/rating',
      visible: (row) => _status(row) == 'COMPLETED',
      fields: const [
        PromptField(
          name: 'score',
          label: 'Stars',
          kind: PromptKind.choice,
          inBody: true,
          options: [
            Choice('5', '5 - Excellent'),
            Choice('4', '4 - Good'),
            Choice('3', '3 - Fine'),
            Choice('2', '2 - Poor'),
            Choice('1', '1 - Bad'),
          ],
        ),
        PromptField(
          name: 'comment',
          label: 'Comment (optional)',
          kind: PromptKind.multiline,
          inBody: true,
          required: false,
        ),
      ],
      successMessage: 'Thanks for rating',
    ),
    RowAction(
      label: 'Report a problem',
      icon: Icons.flag_outlined,
      method: 'POST',
      path: (_) => '/complaints',
      visible: (row) => _status(row) != 'PENDING',
      fixedBody: (row) => {'collectionRequestId': row['id']},
      fields: const [
        PromptField(
          name: 'category',
          label: 'Category',
          kind: PromptKind.choice,
          inBody: true,
          options: complaintCategoryChoices,
        ),
        PromptField(
          name: 'description',
          label: 'Describe the problem',
          kind: PromptKind.multiline,
          inBody: true,
        ),
      ],
      successMessage: 'Complaint filed',
    ),
    RowAction(
      label: 'Cancel',
      icon: Icons.cancel_outlined,
      method: 'DELETE',
      danger: true,
      path: (row) => '$base/${row['id']}',
      visible: (row) =>
          const ['PENDING', 'ASSIGNED', 'ACCEPTED'].contains(_status(row)),
      fields: const [
        PromptField(name: 'reason', label: 'Reason (optional)', required: false),
      ],
      successMessage: 'Request cancelled',
    ),
  ];
}

List<RowAction> collectorRequestActions(RequestKind kind) {
  final base = '/${kind.path}';
  return [
    RowAction(
      label: 'Accept',
      icon: Icons.check_circle_outline,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/accept',
      visible: (row) => _status(row) == 'ASSIGNED',
      successMessage: 'Job accepted',
    ),
    RowAction(
      label: 'Decline',
      icon: Icons.block_outlined,
      method: 'PUT',
      danger: true,
      path: (row) => '$base/${row['id']}/decline',
      visible: (row) => _status(row) == 'ASSIGNED',
      fields: const [
        PromptField(name: 'reason', label: 'Reason (optional)', required: false),
      ],
      successMessage: 'Job declined',
    ),
    RowAction(
      label: 'Start job',
      icon: Icons.play_arrow_rounded,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/status',
      fixedQuery: (_) => {'status': 'IN_PROGRESS'},
      visible: (row) => const ['ASSIGNED', 'ACCEPTED'].contains(_status(row)),
      successMessage: 'Job started',
    ),
    RowAction(
      label: 'Mark complete',
      icon: Icons.task_alt_outlined,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/status',
      fixedQuery: (_) => {'status': 'COMPLETED'},
      confirm: 'Mark this job as completed? The client will be asked to confirm.',
      visible: (row) => _status(row) == 'IN_PROGRESS',
      successMessage: 'Job completed',
    ),
    RowAction(
      label: 'Report a problem',
      icon: Icons.flag_outlined,
      method: 'POST',
      path: (_) => '/complaints',
      fixedBody: (row) => {'collectionRequestId': row['id']},
      fields: const [
        PromptField(
          name: 'category',
          label: 'Category',
          kind: PromptKind.choice,
          inBody: true,
          options: complaintCategoryChoices,
        ),
        PromptField(
          name: 'description',
          label: 'Describe the problem',
          kind: PromptKind.multiline,
          inBody: true,
        ),
      ],
      successMessage: 'Complaint filed',
    ),
  ];
}

/// Back-office controls over any request.
List<RowAction> staffRequestActions(RequestKind kind, {bool canEdit = true}) {
  if (!canEdit) return const [];
  final base = '/admin/${kind.adminPath}';
  return [
    RowAction(
      label: 'Assign',
      labelFor: (row) => _hasCollector(row) ? 'Reassign' : 'Assign',
      icon: Icons.person_add_alt_1_outlined,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/assign',
      visible: (row) => !const ['COMPLETED', 'CANCELLED'].contains(_status(row)),
      fields: const [
        PromptField(
          name: 'collectorId',
          label: 'Collector',
          kind: PromptKind.choice,
          loader: loadCollectorChoicesForStaff,
        ),
      ],
      successMessage: 'Collector assigned',
    ),
    RowAction(
      label: 'Change status',
      icon: Icons.swap_horiz,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/status',
      fields: const [
        PromptField(
          name: 'status',
          label: 'New status',
          kind: PromptKind.choice,
          options: requestStatusChoices,
        ),
        PromptField(name: 'reason', label: 'Reason (optional)', required: false),
      ],
      successMessage: 'Status updated',
    ),
    RowAction(
      label: 'Payment status',
      icon: Icons.payments_outlined,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/payment-status',
      fields: const [
        PromptField(
          name: 'paymentStatus',
          label: 'Payment status',
          kind: PromptKind.choice,
          options: paymentStatusChoices,
        ),
      ],
      successMessage: 'Payment status updated',
    ),
    RowAction(
      label: 'Set price',
      icon: Icons.sell_outlined,
      method: 'PUT',
      path: (row) => '$base/${row['id']}/quote',
      fields: const [
        PromptField(name: 'quotedPrice', label: 'Price in USD', kind: PromptKind.number),
      ],
      successMessage: 'Price updated',
    ),
  ];
}

RecordSpec complaintRecord({void Function(BuildContext, Json)? onOpen, bool showPerson = false}) {
  return RecordSpec(
    icon: Icons.flag_outlined,
    avatarUserId: showPerson ? (row) => (row['reporterId'] ?? '').toString() : null,
    title: (row) => prettyEnum((row['category'] ?? 'OTHER').toString()),
    subtitle: (row) {
      final who = (row['reporterName'] ?? row['reporterEmail'] ?? '').toString();
      final when = displayValue(row['createdAt']);
      return who.isEmpty ? when : '$who  -  $when';
    },
    badgeKeys: const ['status', 'requestType'],
    fields: [
      FieldSpec.key('Description', 'description'),
      FieldSpec.key('Request', 'collectionRequestId'),
      FieldSpec.key('Email', 'reporterEmail'),
    ],
    onOpen: onOpen,
  );
}
