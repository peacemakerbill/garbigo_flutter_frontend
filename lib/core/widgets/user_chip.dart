import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/admin/user_models.dart' show roleLabel;
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';

/// What the platform knows about a person, enough to draw their picture and name wherever only an id was kept.
class PersonCard {
  const PersonCard({
    required this.id,
    required this.name,
    this.email = '',
    this.photo,
    this.cover,
    this.role = '',
    this.active = true,
  });

  factory PersonCard.fromJson(String id, Map<String, dynamic> j) {
    String s(dynamic v) => v == null ? '' : v.toString();
    final full = s(j['fullName']).trim();
    final built = '${s(j['firstName'])} ${s(j['lastName'])}'.trim();
    final name = full.isNotEmpty ? full : (built.isNotEmpty ? built : (s(j['username']).isNotEmpty ? s(j['username']) : s(j['email'])));
    return PersonCard(
      id: id,
      name: name.isEmpty ? 'Unknown person' : name,
      email: s(j['email']),
      photo: s(j['profilePictureUrl']).isEmpty ? null : s(j['profilePictureUrl']),
      cover: s(j['coverPhotoUrl']).isEmpty ? null : s(j['coverPhotoUrl']),
      role: s(j['role']),
      active: j['active'] != false,
    );
  }

  final String id;
  final String name;
  final String email;
  final String? photo;
  final String? cover;
  final String role;
  final bool active;
}

/// Looks a person up once and keeps the answer, so a list of fifty rows asks for each person a single time.
final personCardProvider = FutureProvider.family<PersonCard?, String>((ref, id) async {
  if (id.isEmpty) return null;
  final link = ref.keepAlive();
  try {
    final r = await ref.read(socialDioProvider).get('/profile/$id');
    if (r.data is! Map) return null;
    return PersonCard.fromJson(id, Map<String, dynamic>.from(r.data as Map));
  } catch (_) {
    // Do not keep a failure, so the next look tries again.
    link.close();
    return null;
  }
});

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.name, this.photo, this.radius = 16});

  final String name;
  final String? photo;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final has = photo != null && photo!.isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: p.primarySoft,
      foregroundImage: has ? NetworkImage(photo!) : null,
      onForegroundImageError: has ? (_, __) {} : null,
      child: Text(
        _initials(name),
        style: TextStyle(color: p.primary, fontWeight: FontWeight.w800, fontSize: radius * 0.72),
      ),
    );
  }
}

/// A person's picture and name that opens a small card with their details, a button to their full profile and one to
/// message them. Pass [name] and [photo] when the row already has them. Otherwise only the id is needed.
class UserChip extends ConsumerWidget {
  const UserChip({
    super.key,
    required this.userId,
    this.name,
    this.photo,
    this.subtitle,
    this.radius = 15,
    this.showRole = false,
    this.bold = true,
  });

  final String userId;
  final String? name;
  final String? photo;
  final String? subtitle;
  final double radius;
  final bool showRole;
  final bool bold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final known = (name ?? '').trim().isNotEmpty;
    final card = (known && photo != null) ? null : ref.watch(personCardProvider(userId)).valueOrNull;
    final shownName = known ? name!.trim() : (card?.name ?? 'Loading');
    final shownPhoto = (photo != null && photo!.isNotEmpty) ? photo : card?.photo;
    final role = card?.role ?? '';
    return MouseRegion(
      cursor: userId.isEmpty ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: userId.isEmpty ? null : () => showPersonPreview(context, userId),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonAvatar(name: shownName, photo: shownPhoto, radius: radius),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shownName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textStrong,
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13.5,
                      decoration: TextDecoration.underline,
                      decorationColor: p.outline,
                    ),
                  ),
                  if ((subtitle ?? '').isNotEmpty || (showRole && role.isNotEmpty))
                    Text(
                      (subtitle ?? '').isNotEmpty ? subtitle! : roleLabel(role),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontSize: 11.5),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small card: who it is, their role and numbers, with a way to their profile and to a chat.
Future<void> showPersonPreview(BuildContext context, String userId) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PreviewDialog(userId: userId),
  );
}

class _PreviewDialog extends ConsumerWidget {
  const _PreviewDialog({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final me = ref.watch(userProvider).user?.id;
    final card = ref.watch(personCardProvider(userId));
    final stats = ref.watch(_statsProvider(userId)).valueOrNull;
    return Dialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p.radius + 4)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: card.when(
          loading: () => const SizedBox(height: 180, child: Center(child: CircularProgressIndicator())),
          error: (_, __) => const SizedBox(height: 120, child: Center(child: Text('Could not load this person.'))),
          data: (person) {
            if (person == null) {
              return const Padding(padding: EdgeInsets.all(28), child: Text('This person could not be found.'));
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 120 + 40,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: 120,
                        child: person.cover != null
                            ? Image.network(person.cover!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _plain(p))
                            : _plain(p),
                      ),
                      Positioned(
                        left: 20,
                        top: 120 - 40,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
                          child: PersonAvatar(name: person.name, photo: person.photo, radius: 38),
                        ),
                      ),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, color: Colors.white),
                          style: IconButton.styleFrom(backgroundColor: Colors.black38),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w700, fontSize: 21),
                      ),
                      if (person.email.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(person.email, style: TextStyle(color: p.textMuted, fontSize: 13)),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (person.role.isNotEmpty) _tag(p, roleLabel(person.role), p.primary),
                          if (!person.active) _tag(p, 'Switched off', p.danger),
                        ],
                      ),
                      if (stats != null) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            _stat(p, '${stats.$1}', 'Followers'),
                            _stat(p, '${stats.$2}', 'Following'),
                            _stat(p, stats.$3 == 0 ? 'None' : stats.$3.toStringAsFixed(1), 'Rating'),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            final router = GoRouter.of(context);
                            Navigator.of(context).pop();
                            openProfile(context, userId, router: router);
                          },
                          icon: const Icon(Icons.person_outline, size: 18),
                          label: const Text('Open profile'),
                        ),
                      ),
                      if (me != null && me != userId) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              openChatWith(context, ref, userId: userId, title: person.name);
                            },
                            icon: const Icon(Icons.chat_bubble_outline, size: 18),
                            label: const Text('Message'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _plain(GarbigoPalette p) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [p.hero, p.primary], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
      );

  Widget _tag(GarbigoPalette p, String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      );

  Widget _stat(GarbigoPalette p, String value, String label) => Expanded(
        child: Column(
          children: [
            Text(value, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 18)),
            Text(label, style: TextStyle(color: p.textMuted, fontSize: 11.5)),
          ],
        ),
      );
}

/// Followers, following and average rating as a record, or null when the social service did not answer.
final _statsProvider = FutureProvider.family<(int, int, double)?, String>((ref, id) async {
  try {
    final r = await ref.read(socialDioProvider).get('/stats/$id');
    if (r.data is! Map) return null;
    final j = Map<String, dynamic>.from(r.data as Map);
    return (
      (j['followersCount'] as num? ?? 0).toInt(),
      (j['followingCount'] as num? ?? 0).toInt(),
      (j['averageRating'] as num? ?? 0).toDouble(),
    );
  } catch (_) {
    return null;
  }
});
