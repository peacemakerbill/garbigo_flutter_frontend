import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/admin/user_models.dart' show roleLabel;
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';
import 'package:garbigo_frontend/features/profile/providers/profile_view_provider.dart';
import 'package:garbigo_frontend/features/social/models/review_response_dto.dart';
import 'package:garbigo_frontend/features/social/models/review_update_request.dart';
import 'package:garbigo_frontend/features/social/models/social_action_request.dart';
import 'package:garbigo_frontend/features/social/providers/social_provider.dart';

/// A person's whole profile in a floating card, opened from anywhere their name or picture shows. It has what the auth
/// service knows about them (name, username, email, phone, role), their numbers, the social buttons (message, follow,
/// like, review) and what people wrote about them. Nothing is left behind: the card never replaces the page, it floats
/// over it, so closing it returns to exactly where the person was.
Future<void> showProfileCard(BuildContext context, String userId) {
  if (userId.isEmpty) return Future<void>.value();
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: context.palette.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.palette.radius + 6)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 760),
        child: _ProfileCard(userId: userId),
      ),
    ),
  );
}

/// Writing a review, or changing one already written. Shared by the floating card and the full profile page.
Future<void> showReviewEditor(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  ReviewResponseDto? existing,
}) {
  var rating = existing?.rating ?? 5;
  final comment = TextEditingController(text: existing?.comment);
  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setInner) {
        final p = context.palette;
        return AlertDialog(
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          title: Text(existing == null ? 'Write a review' : 'Update your review'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    5,
                    (i) => IconButton(
                      icon: Icon(
                        i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: i < rating ? p.warning : p.textMuted,
                        size: 34,
                      ),
                      onPressed: () => setInner(() => rating = i + 1),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: comment,
                  decoration: const InputDecoration(hintText: 'Share your experience'),
                  maxLines: 5,
                  maxLength: 500,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final notifier = ref.read(socialProvider(userId).notifier);
                if (existing == null) {
                  await notifier.addReview(SocialActionRequest(
                    targetId: userId,
                    targetType: 'USER',
                    rating: rating,
                    comment: comment.text.trim(),
                  ));
                } else {
                  await notifier.updateReview(
                    existing.id,
                    userId,
                    ReviewUpdateRequest(rating: rating, comment: comment.text.trim()),
                  );
                }
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    ),
  ).whenComplete(comment.dispose);
}

class _ProfileCard extends ConsumerStatefulWidget {
  const _ProfileCard({required this.userId});

  final String userId;

  @override
  ConsumerState<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends ConsumerState<_ProfileCard> {
  bool _allReviews = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(socialProvider(widget.userId).notifier).refreshAll(widget.userId);
      if (!mounted) return;
      // Looking at a profile counts as a visit, the same as opening its page.
      await ref.read(profileViewProvider.notifier).recordProfileView(widget.userId);
    });
  }

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    Helpers.showToast('$label copied');
  }

  /// Closes the card first, then opens the next thing, so the next thing is not stacked under a card nobody wants.
  void _leaveThen(void Function(GoRouter router) next) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    next(router);
  }

  Future<void> _confirmUnfollow() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Unfollow'),
        content: const Text('Stop following this person?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.palette.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Unfollow'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await ref.read(socialProvider(widget.userId).notifier).unfollow(widget.userId);
  }

  Future<void> _confirmDelete(ReviewResponseDto review) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Delete review'),
        content: const Text('Delete this review? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.palette.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await ref.read(socialProvider(widget.userId).notifier).deleteReview(review.id, widget.userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final id = widget.userId;
    final me = ref.watch(userProvider).user?.id;
    final own = me == id;
    final cardAsync = ref.watch(personCardProvider(id));
    final social = ref.watch(socialProvider(id));
    final person = cardAsync.value;

    if (cardAsync.isLoading && person == null) {
      return const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()));
    }
    if (person == null) {
      return SizedBox(
        height: 200,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('This profile could not be loaded.', style: TextStyle(color: p.textMuted)),
              const SizedBox(height: 10),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
            ],
          ),
        ),
      );
    }

    final photo = (social.profileAvatarUrl ?? '').isNotEmpty ? social.profileAvatarUrl : person.photo;
    final cover = (social.profileCoverUrl ?? '').isNotEmpty ? social.profileCoverUrl : person.cover;
    final stats = social.stats;
    final busy = social.isLoading;
    final notifier = ref.read(socialProvider(id).notifier);
    final reviews = social.reviews;
    final shown = _allReviews ? reviews : reviews.take(3).toList();

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          children: [
            SizedBox(
              height: 130 + 44,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 130,
                    child: (cover ?? '').isNotEmpty
                        ? Image.network(cover!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _plainCover(p))
                        : _plainCover(p),
                  ),
                  Positioned(
                    left: 22,
                    top: 130 - 44,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
                      child: PersonAvatar(name: person.name, photo: photo, radius: 42),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w800, fontSize: 23),
                  ),
                  if (person.username.isNotEmpty)
                    Text('@${person.username}', style: TextStyle(color: p.textMuted, fontSize: 14)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (person.role.isNotEmpty) _pill(p, Icons.badge_outlined, roleLabel(person.role), p.primary),
                      if (own) _pill(p, Icons.person_pin_outlined, 'This is you', p.secondary),
                      if (!person.active) _pill(p, Icons.block, 'Switched off', p.danger),
                      if (social.currentLocation != null) _pill(p, Icons.location_on_outlined, 'Location shared', p.success),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (!own)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _leaveThen((router) {
                            openChatWith(context, ref, userId: id, title: person.name);
                          }),
                          icon: const Icon(Icons.chat_bubble_outline, size: 17),
                          label: const Text('Message'),
                        ),
                        social.isFollowing
                            ? OutlinedButton.icon(
                                onPressed: busy ? null : _confirmUnfollow,
                                icon: Icon(Icons.person_remove_outlined, size: 17, color: p.danger),
                                label: const Text('Unfollow'),
                              )
                            : OutlinedButton.icon(
                                onPressed: busy ? null : () => notifier.follow(id),
                                icon: const Icon(Icons.person_add_alt_1_outlined, size: 17),
                                label: const Text('Follow'),
                              ),
                        OutlinedButton.icon(
                          onPressed: busy ? null : () => social.isLiked ? notifier.unlike(id) : notifier.like(id),
                          icon: Icon(
                            social.isLiked ? Icons.favorite : Icons.favorite_border,
                            size: 17,
                            color: social.isLiked ? p.danger : null,
                          ),
                          label: Text(social.isLiked ? 'Liked' : 'Like'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => showReviewEditor(context, ref, userId: id),
                          icon: const Icon(Icons.rate_review_outlined, size: 17),
                          label: const Text('Review'),
                        ),
                      ],
                    ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(p.radius),
                    ),
                    child: Row(
                      children: [
                        _stat(p, '${stats?.followersCount ?? 0}', 'Followers'),
                        _stat(p, '${stats?.followingCount ?? 0}', 'Following'),
                        _stat(p, '${stats?.likesCount ?? 0}', 'Likes'),
                        _stat(
                          p,
                          (stats == null || stats.averageRating == 0) ? 'None' : stats.averageRating.toStringAsFixed(1),
                          'Rating',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text('About', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 6),
                  _detail(p, Icons.alternate_email, 'Username', person.username.isEmpty ? '' : '@${person.username}'),
                  _detail(p, Icons.email_outlined, 'Email', person.email, copy: true),
                  _detail(p, Icons.phone_outlined, 'Phone', person.phone, copy: true),
                  _detail(p, Icons.badge_outlined, 'Role', person.role.isEmpty ? '' : roleLabel(person.role)),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Reviews (${reviews.length})',
                          style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                      ),
                      if (reviews.length > 3)
                        TextButton(
                          onPressed: () => setState(() => _allReviews = !_allReviews),
                          child: Text(_allReviews ? 'Show fewer' : 'Show all ${reviews.length}'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (reviews.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        own ? 'Nobody has reviewed you yet.' : 'No reviews yet. Be the first to write one.',
                        style: TextStyle(color: p.textMuted, fontSize: 13),
                      ),
                    )
                  else
                    for (final review in shown)
                      _ReviewRow(
                        review: review,
                        mine: me != null && review.reviewerId == me,
                        onEdit: () => showReviewEditor(context, ref, userId: id, existing: review),
                        onDelete: () => _confirmDelete(review),
                      ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _leaveThen((router) => openProfile(context, id, router: router)),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Open the full profile page'),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          right: 8,
          top: 8,
          child: IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: Colors.white),
            style: IconButton.styleFrom(backgroundColor: Colors.black38),
          ),
        ),
      ],
    );
  }

  Widget _plainCover(GarbigoPalette p) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [p.hero, p.primary], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
      );

  Widget _pill(GarbigoPalette p, IconData icon, String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ],
        ),
      );

  Widget _stat(GarbigoPalette p, String value, String label) => Expanded(
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w800, fontSize: 19),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: p.textMuted, fontSize: 12)),
          ],
        ),
      );

  Widget _detail(GarbigoPalette p, IconData icon, String label, String value, {bool copy = false}) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.textMuted),
          const SizedBox(width: 12),
          SizedBox(width: 78, child: Text(label, style: TextStyle(color: p.textMuted, fontSize: 13))),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(color: p.textStrong, fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
          if (copy)
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _copy(label, value),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.copy, size: 15, color: p.textMuted),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.review, required this.mine, required this.onEdit, required this.onDelete});

  final ReviewResponseDto review;
  final bool mine;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final date = '${review.createdAt.day}/${review.createdAt.month}/${review.createdAt.year}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(p.radius),
        border: Border.all(color: p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: UserChip(
                    userId: review.reviewerId,
                    name: review.reviewerName,
                    photo: review.reviewerProfilePictureUrl,
                    subtitle: mine ? 'You, $date' : date,
                    radius: 17,
                  ),
                ),
              ),
              for (var i = 0; i < 5; i++)
                Icon(
                  i < review.rating ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 16,
                  color: i < review.rating ? p.warning : p.outline,
                ),
            ],
          ),
          if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(review.comment!, style: TextStyle(color: p.textStrong, height: 1.45, fontSize: 13.5)),
          ],
          if (mine)
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                children: [
                  TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 15), label: const Text('Edit')),
                  TextButton.icon(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(foregroundColor: p.danger),
                    icon: const Icon(Icons.delete_outline, size: 15),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
