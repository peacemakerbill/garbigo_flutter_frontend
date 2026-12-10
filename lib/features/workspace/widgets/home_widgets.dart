import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/profile_card.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/payment_notice.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Good morning';
  if (now.hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String longDate(DateTime now) => '${_weekdays[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]}';

String upperOf(dynamic value) => (value ?? '').toString().toUpperCase();

/// A small fact shown as a pill on the hero, such as "2 active requests".
class HeroFact {
  const HeroFact(this.icon, this.text);
  final IconData icon;
  final String text;
}

/// A button on the hero. The filled one is the main thing to do, the others sit quietly beside it.
class HeroAction {
  const HeroAction(this.icon, this.label, this.onTap, {this.filled = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
}

/// The top of every home page: the signed in person's picture, name, username, email and role, a greeting, a few facts
/// about their day, and the buttons they use most. The picture and the name open their full profile card.
class HomeHero extends ConsumerWidget {
  const HomeHero({super.key, this.facts = const [], this.actions = const []});

  final List<HeroFact> facts;
  final List<HeroAction> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final user = ref.watch(userProvider).user;
    final now = DateTime.now();
    final first = (user?.firstName ?? '').trim();
    final built = '${user?.firstName ?? ''} ${user?.lastName ?? ''}'.trim();
    final fullName = built.isNotEmpty ? built : (user?.username ?? '');
    final greetName = first.isNotEmpty ? first : ((user?.username ?? '').isNotEmpty ? user!.username : 'there');
    final role = (user?.role ?? '').isEmpty ? '' : prettyEnum(user!.role.replaceFirst('ROLE_', ''));
    final handle = [
      if ((user?.username ?? '').isNotEmpty) '@${user!.username}',
      if ((user?.email ?? '').isNotEmpty) user!.email,
    ].join('   ');
    final id = user?.id ?? '';

    void openCard() {
      if (id.isNotEmpty) showProfileCard(context, id);
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(p.radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.hero, Color.lerp(p.hero, p.primary, 0.55) ?? p.primary],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: openCard,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: p.onHero.withValues(alpha: 0.55), width: 2),
                  ),
                  child: PersonAvatar(
                    name: fullName.isEmpty ? 'You' : fullName,
                    photo: user?.profilePictureUrl,
                    radius: 30,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      longDate(now),
                      style: TextStyle(color: p.onHero.withValues(alpha: 0.75), fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${greetingFor(now)}, $greetName',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.onHero,
                        fontFamily: p.displayFont,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        height: 1.15,
                      ),
                    ),
                    if (handle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: openCard,
                        child: Text(
                          handle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.onHero.withValues(alpha: 0.8), fontSize: 12.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (role.isNotEmpty) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.onHero.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    role,
                    style: TextStyle(color: p.onHero, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final fact in facts)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.onHero.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.onHero.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(fact.icon, size: 15, color: p.onHero),
                        const SizedBox(width: 6),
                        Text(
                          fact.text,
                          style: TextStyle(color: p.onHero, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (actions.isNotEmpty || id.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final action in actions)
                  action.filled
                      ? FilledButton.icon(
                          onPressed: action.onTap,
                          style: FilledButton.styleFrom(backgroundColor: p.onHero, foregroundColor: p.hero),
                          icon: Icon(action.icon, size: 18),
                          label: Text(action.label),
                        )
                      : OutlinedButton.icon(
                          onPressed: action.onTap,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.onHero,
                            side: BorderSide(color: p.onHero.withValues(alpha: 0.5)),
                          ),
                          icon: Icon(action.icon, size: 18),
                          label: Text(action.label),
                        ),
                if (id.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: openCard,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.onHero,
                      side: BorderSide(color: p.onHero.withValues(alpha: 0.5)),
                    ),
                    icon: const Icon(Icons.badge_outlined, size: 18),
                    label: const Text('My profile'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A row of "see all" text used on the right of a section heading.
Widget seeAll(BuildContext context, VoidCallback onTap, {String label = 'See all'}) {
  final p = context.palette;
  return TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(foregroundColor: p.primary, padding: const EdgeInsets.symmetric(horizontal: 10)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 2),
        const Icon(Icons.chevron_right, size: 18),
      ],
    ),
  );
}

/// Puts two cards side by side when there is room, one under the other when there is not.
class TwoUp extends StatelessWidget {
  const TwoUp({super.key, required this.left, required this.right, this.leftFlex = 3, this.rightFlex = 2});

  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 820) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: leftFlex, child: left),
              const SizedBox(width: 12),
              Expanded(flex: rightFlex, child: right),
            ],
          );
        }
        return Column(children: [left, const SizedBox(height: 12), right]);
      },
    );
  }
}

/// A quick action: a tinted icon, a name, one line saying what it does, and an arrow.
class ActionCard extends StatelessWidget {
  const ActionCard({super.key, required this.icon, required this.label, this.caption, required this.onTap, this.tone});

  final IconData icon;
  final String label;
  final String? caption;
  final VoidCallback onTap;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = tone ?? p.primary;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: tint(color, 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: p.textMuted),
        ],
      ),
    );
  }
}

/// One request or job as a row: what it is, where and when, its price and status, and the other person on it.
/// [person] is the collector for a client and the client for a collector.
class RequestRow extends StatelessWidget {
  const RequestRow({super.key, required this.row, this.personKey = 'collectorId', required this.onTap});

  final Json row;
  final String personKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final septic = row['tankVolumeLiters'] != null;
    final title = septic ? 'Septic service' : '${prettyEnum((row['wasteType'] ?? 'GENERAL').toString())} pickup';
    final where = displayValue(row['location']);
    final when = displayValue(row['scheduledAt']);
    final price = row['quotedPrice'];
    final details = row['${personKey}Details'];
    final who = details is Map ? Json.from(details) : const <String, dynamic>{};
    final personId = (row[personKey] ?? '').toString();
    final status = upperOf(row['status']);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
              child: Icon(septic ? Icons.water_drop_outlined : Icons.delete_outline, color: p.primary, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    [if (when.isNotEmpty) when, if (where.isNotEmpty) where].join('  -  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
                  ),
                  if (who.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: InkWell(
                        onTap: personId.isEmpty ? null : () => showProfileCard(context, personId),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PersonAvatar(
                              name: (who['name'] ?? '').toString(),
                              photo: (who['photo'] ?? '').toString(),
                              radius: 9,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                (who['name'] ?? '').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: p.textStrong, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusBadge(status: status),
                if (upperOf(row['paymentStatus']) == 'FAILED' && status != 'CANCELLED') ...[
                  const SizedBox(height: 4),
                  StatusBadge(status: 'FAILED', label: paymentLabel('FAILED')),
                ],
                if (price != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    money(price, (row['currency'] ?? 'USD').toString()),
                    style: TextStyle(color: p.textStrong, fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Several requests in one card, divided by thin lines. Each row opens the page that manages it.
Widget requestListCard(
  BuildContext context,
  List<Json> rows, {
  String personKey = 'collectorId',
  required void Function(Json row) onOpen,
}) {
  final p = context.palette;
  return Panel(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: p.outline),
          RequestRow(row: rows[i], personKey: personKey, onTap: () => onOpen(rows[i])),
        ],
      ],
    ),
  );
}

/// What the person has with an empty section: one line and a button to start.
class EmptyCard extends StatelessWidget {
  const EmptyCard({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: p.primary, size: 28),
          const SizedBox(height: 10),
          Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 4),
          Text(message, style: TextStyle(color: p.textMuted)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// A person with a count under their name, such as a collector the client has used. Opens their profile card.
class PeopleStrip extends StatelessWidget {
  const PeopleStrip({super.key, required this.people});

  /// Each entry: id, name, photo, caption.
  final List<Json> people;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AdaptiveGrid(
      minTileWidth: 250,
      equalHeight: true,
      children: [
        for (final person in people)
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => showProfileCard(context, (person['id'] ?? '').toString()),
            child: Row(
              children: [
                PersonAvatar(
                  name: (person['name'] ?? '').toString(),
                  photo: (person['photo'] ?? '').toString(),
                  radius: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (person['name'] ?? '').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700),
                      ),
                      if ((person['username'] ?? '').toString().isNotEmpty)
                        Text(
                          '@${person['username']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      Text(
                        (person['caption'] ?? '').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.primary, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.open_in_new, size: 16, color: p.textMuted),
              ],
            ),
          ),
      ],
    );
  }
}

/// The people behind a list of requests, most used first. [key] is the field that holds their id. The rows must have
/// been through addPeopleDetails so each has `<key>Details`.
List<Json> peopleFromRows(List<Json> rows, String key, {int limit = 6, String noun = 'job'}) {
  final counts = <String, int>{};
  final details = <String, Json>{};
  for (final row in rows) {
    final id = (row[key] ?? '').toString();
    if (id.isEmpty) continue;
    counts[id] = (counts[id] ?? 0) + 1;
    final d = row['${key}Details'];
    if (d is Map) details[id] = Json.from(d);
  }
  final ids = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  return [
    for (final id in ids.take(limit))
      <String, dynamic>{
        'id': id,
        'name': (details[id]?['name'] ?? 'Person').toString(),
        'username': (details[id]?['username'] ?? '').toString(),
        'photo': (details[id]?['photo'] ?? '').toString(),
        'caption': '${counts[id]} $noun${counts[id] == 1 ? '' : 's'}',
      },
  ];
}

/// The wallet at a glance: the balance, a couple of buttons and the latest movements. It opens the full wallet.
class HomeWalletCard extends StatelessWidget {
  const HomeWalletCard({super.key, required this.wallet, required this.recent, this.label = 'Wallet balance'});

  final Json wallet;
  final List<Json> recent;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currency = (wallet['currency'] ?? 'USD').toString();
    final has = wallet['balance'] != null;
    return Panel(
      onTap: () => openWallet(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: tint(p.secondary, 0.14), borderRadius: BorderRadius.circular(11)),
                child: Icon(Icons.account_balance_wallet_outlined, color: p.secondary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label, style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w600)),
              ),
              Icon(Icons.chevron_right, color: p.textMuted),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            has ? money(wallet['balance'], currency) : 'No wallet yet',
            style: TextStyle(
              color: p.textStrong,
              fontFamily: p.displayFont,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            has ? 'Opens your full wallet' : 'Open the wallet to create one',
            style: TextStyle(color: p.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => openWallet(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add money'),
              ),
              OutlinedButton.icon(
                onPressed: () => openWallet(context),
                icon: const Icon(Icons.north_east, size: 17),
                label: const Text('Send or withdraw'),
              ),
            ],
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: p.outline),
            const SizedBox(height: 6),
            Text('Latest activity', style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w700)),
            for (final tx in recent.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (tx['description'] ?? '').toString().isNotEmpty
                                ? tx['description'].toString()
                                : prettyEnum((tx['type'] ?? 'Transaction').toString()),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            displayValue(tx['createdAt']),
                            style: TextStyle(color: p.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          money(tx['amount'], (tx['currency'] ?? currency).toString()),
                          style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        StatusBadge(status: upperOf(tx['status'])),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A few plain numbers in one card: the figure big and its name under it.
class FactsCard extends StatelessWidget {
  const FactsCard({super.key, required this.title, required this.facts, this.onTap});

  final String title;

  /// Pairs of (figure, name).
  final List<(String, String)> facts;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 26,
            runSpacing: 14,
            children: [
              for (final fact in facts)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fact.$1,
                      style: TextStyle(
                        color: p.primary,
                        fontFamily: p.displayFont,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(fact.$2, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
