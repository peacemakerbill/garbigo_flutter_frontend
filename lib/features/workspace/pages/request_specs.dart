import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/maps/request_map_page.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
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

RecordSpec requestRecord(RequestKind kind) {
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
  return extractItems(body).map((row) {
    final rating = row['averageRating'];
    final id = (row['id'] ?? '').toString();
    final email = (row['email'] ?? '').toString();
    return Choice(
      id,
      (row['name'] ?? row['email'] ?? 'Collector').toString(),
      subtitle: [
        if (email.isNotEmpty) email,
        if (rating != null) '${asDouble(rating).toStringAsFixed(1)} stars',
      ].join('  -  '),
      personId: id,
    );
  }).toList();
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
      icon: Icons.account_balance_wallet_outlined,
      method: 'POST',
      path: (row) => '$base/${row['id']}/pay',
      confirm: 'Pay this request from your wallet balance?',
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

RecordSpec complaintRecord({void Function(BuildContext, Json)? onOpen}) {
  return RecordSpec(
    icon: Icons.flag_outlined,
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
