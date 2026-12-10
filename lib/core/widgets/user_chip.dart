import 'package:garbigo_frontend/core/widgets/profile_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/admin/user_models.dart' show roleLabel;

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
    this.username = '',
    this.phone = '',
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
      username: s(j['username']),
      phone: s(j['phoneNumber']),
    );
  }

  final String id;
  final String name;
  final String email;
  final String? photo;
  final String? cover;
  final String role;
  final bool active;
  final String username;
  final String phone;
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
    final card = (known && photo != null) ? null : ref.watch(personCardProvider(userId)).value;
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

/// Opens a person's floating profile card, with their details and the social buttons. Every name and picture in the app
/// that can be tapped comes here.
Future<void> showPersonPreview(BuildContext context, String userId) => showProfileCard(context, userId);
