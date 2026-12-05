import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/admin/user_models.dart' show roleLabel;
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';
import 'package:garbigo_frontend/features/profile/models/profile_view_dto.dart';
import 'package:garbigo_frontend/features/profile/providers/profile_view_provider.dart';
import 'package:garbigo_frontend/features/social/models/review_response_dto.dart';
import 'package:garbigo_frontend/features/social/models/review_update_request.dart';
import 'package:garbigo_frontend/features/social/models/social_action_request.dart';
import 'package:garbigo_frontend/features/social/providers/social_provider.dart';

/// Another person's profile: a cover and picture, what they are, how to reach them, and tabs for how people rate them,
/// where they are and who has looked.
class OtherUserProfileScreen extends ConsumerStatefulWidget {
  final String userId;
  const OtherUserProfileScreen({super.key, required this.userId});

  @override
  ConsumerState<OtherUserProfileScreen> createState() => _OtherUserProfileScreenState();
}

class _OtherUserProfileScreenState extends ConsumerState<OtherUserProfileScreen> with SingleTickerProviderStateMixin {
  late final _provider = socialProvider(widget.userId);
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final MapController _mapController = MapController();
  ProfileViewStatsDto? _viewStats;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAllData());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    await ref.read(_provider.notifier).refreshAll(widget.userId);
    await ref.read(profileViewProvider.notifier).recordProfileView(widget.userId);
    await _loadViewStats();
  }

  Future<void> _loadViewStats() async {
    try {
      final response = await ref.read(rootDioProvider).get('/profile-views/stats/${widget.userId}');
      if (!mounted) return;
      setState(() => _viewStats = ProfileViewStatsDto.fromJson(response.data));
    } catch (e) {
      debugPrint('Failed to load profile views stats: $e');
    }
  }

  void _back() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final social = ref.watch(_provider);
    final me = ref.watch(userProvider).user;
    final own = me?.id == widget.userId;
    final card = ref.watch(personCardProvider(widget.userId)).valueOrNull;
    final name = _name(social, me, card);
    final photo = (social.profileAvatarUrl ?? '').isNotEmpty ? social.profileAvatarUrl : card?.photo;
    final cover = (social.profileCoverUrl ?? '').isNotEmpty ? social.profileCoverUrl : card?.cover;
    final email = social.profileEmail ?? card?.email ?? '';
    final role = card?.role ?? '';

    return Scaffold(
      backgroundColor: p.background,
      body: RefreshIndicator(
        color: p.primary,
        onRefresh: _loadAllData,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 940;
            final header = _header(p, name: name, photo: photo, cover: cover, email: email, role: role, own: own, social: social);
            final body = _tabBody(p, social, me?.id, own);
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: header),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(wide ? 32 : 14, 14, wide ? 32 : 14, 40),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1040),
                        child: wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(width: 320, child: _sideColumn(p, social, own)),
                                  const SizedBox(width: 20),
                                  Expanded(child: body),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [_sideColumn(p, social, own), const SizedBox(height: 14), body],
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _name(SocialState s, dynamic me, PersonCard? card) {
    if (me?.id == widget.userId) {
      final n = '${me?.firstName ?? ''} ${me?.lastName ?? ''}'.trim();
      return n.isNotEmpty ? n : 'My profile';
    }
    final fromSocial = s.profileDisplayName ?? '';
    if (fromSocial.isNotEmpty) return fromSocial;
    return card?.name ?? 'Profile';
  }

  Widget _header(
    GarbigoPalette p, {
    required String name,
    required String? photo,
    required String? cover,
    required String email,
    required String role,
    required bool own,
    required SocialState social,
  }) {
    return Column(
      children: [
        SizedBox(
          height: 250,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if ((cover ?? '').isNotEmpty)
                Image.network(cover!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _plainCover(p))
              else
                _plainCover(p),
              // A soft fade so the white controls and the name stay readable on any photo.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black.withValues(alpha: 0.35), Colors.transparent, Colors.black.withValues(alpha: 0.25)],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: IconButton(
                      onPressed: _back,
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      style: IconButton.styleFrom(backgroundColor: Colors.black38),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          color: p.surface,
          width: double.infinity,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.start,
                    spacing: 18,
                    runSpacing: 6,
                    children: [
                      // The picture hangs over the cover. Only its lower part takes up room in this row.
                      SizedBox(
                        width: 120,
                        height: 74,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              top: -46,
                              left: 0,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle, border: Border.all(color: p.outline)),
                                child: GestureDetector(
                                  onTap: (photo ?? '').isEmpty ? null : () => _viewPhoto(photo!),
                                  child: PersonAvatar(name: name, photo: photo, radius: 56),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w800, fontSize: 26, height: 1.15),
                              ),
                              if (email.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(email, style: TextStyle(color: p.textMuted, fontSize: 14))),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (role.isNotEmpty) _pill(p, Icons.badge_outlined, roleLabel(role), p.primary),
                                  if (own) _pill(p, Icons.person_pin_outlined, 'This is you', p.secondary),
                                  if (social.currentLocation != null) _pill(p, Icons.location_on_outlined, 'Location shared', p.success),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(height: 1, color: p.outline),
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

  void _viewPhoto(String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(onPressed: () => Navigator.of(ctx).pop(), icon: const Icon(Icons.close, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sideColumn(GarbigoPalette p, SocialState social, bool own) {
    final stats = social.stats;
    final busy = social.isLoading;
    final notifier = ref.read(_provider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!own)
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: () => openChatWith(context, ref, userId: widget.userId, title: social.profileDisplayName),
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Message'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: social.isFollowing
                          ? OutlinedButton.icon(
                              onPressed: busy ? null : _confirmUnfollow,
                              icon: Icon(Icons.person_remove_outlined, size: 18, color: p.danger),
                              label: const Text('Unfollow'),
                            )
                          : OutlinedButton.icon(
                              onPressed: busy ? null : () => notifier.follow(widget.userId),
                              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                              label: const Text('Follow'),
                            ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => social.isLiked ? notifier.unlike(widget.userId) : notifier.like(widget.userId),
                        icon: Icon(social.isLiked ? Icons.favorite : Icons.favorite_border, size: 18, color: social.isLiked ? p.danger : null),
                        label: Text(social.isLiked ? 'Liked' : 'Like'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _showReviewDialog(null),
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: const Text('Write a review'),
                ),
              ],
            ),
          ),
        if (!own) const SizedBox(height: 12),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Row(
                children: [
                  _stat(p, Icons.people_outline, '${stats?.followersCount ?? 0}', 'Followers'),
                  _stat(p, Icons.person_outline, '${stats?.followingCount ?? 0}', 'Following'),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _stat(p, Icons.favorite_border, '${stats?.likesCount ?? 0}', 'Likes'),
                  _stat(
                    p,
                    Icons.star_outline,
                    (stats == null || stats.averageRating == 0) ? 'None' : stats.averageRating.toStringAsFixed(1),
                    'Rating',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stat(GarbigoPalette p, IconData icon, String value, String label) => Expanded(
        child: Column(
          children: [
            Icon(icon, size: 20, color: p.primary),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontWeight: FontWeight.w800, fontSize: 20)),
            Text(label, style: TextStyle(color: p.textMuted, fontSize: 12)),
          ],
        ),
      );

  Widget _tabBody(GarbigoPalette p, SocialState social, String? myId, bool own) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            controller: _tabs,
            labelColor: p.primary,
            unselectedLabelColor: p.textMuted,
            indicatorColor: p.primary,
            dividerColor: p.outline,
            onTap: (_) => setState(() {}),
            tabs: [
              Tab(text: 'Reviews (${social.reviews.length})'),
              const Tab(text: 'Location'),
              Tab(text: 'Visitors${_viewStats == null ? '' : ' (${_viewStats!.totalViews})'}'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: switch (_tabs.index) {
              0 => _reviews(p, social, myId, own),
              1 => _location(p, social),
              _ => _visitors(p),
            },
          ),
        ],
      ),
    );
  }

  Widget _empty(GarbigoPalette p, IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Column(
            children: [
              Icon(icon, size: 44, color: p.textMuted),
              const SizedBox(height: 10),
              Text(text, style: TextStyle(color: p.textMuted)),
            ],
          ),
        ),
      );

  Widget _reviews(GarbigoPalette p, SocialState social, String? myId, bool own) {
    if (social.reviews.isEmpty) {
      return _empty(p, Icons.rate_review_outlined, own ? 'Nobody has reviewed you yet.' : 'No reviews yet. Be the first to write one.');
    }
    return Column(
      children: [
        for (final review in social.reviews)
          _ReviewTile(
            review: review,
            mine: myId != null && review.reviewerId == myId,
            onEdit: () => _showReviewDialog(review),
            onDelete: () => _confirmDelete(review.id, widget.userId),
          ),
      ],
    );
  }

  Widget _location(GarbigoPalette p, SocialState social) {
    final location = social.currentLocation;
    if (location == null) return _empty(p, Icons.location_off_outlined, 'This person has not shared a location.');
    final position = LatLng(location.latitude, location.longitude);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Last seen ${location.timestamp?.toLocal().toString().substring(0, 16) ?? 'recently'}',
          style: TextStyle(color: p.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(p.radius),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(initialCenter: position, initialZoom: 15),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.garbigo.frontend',
                  tileProvider: NetworkTileProvider(),
                ),
                MarkerLayer(
                  markers: [
                    Marker(point: position, width: 50, height: 50, child: Icon(Icons.location_pin, color: p.primary, size: 46)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _visitors(GarbigoPalette p) {
    final s = _viewStats;
    if (s == null) return _empty(p, Icons.visibility_outlined, 'Visitor numbers are not available.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _stat(p, Icons.visibility_outlined, '${s.totalViews}', 'Total'),
            _stat(p, Icons.groups_outlined, '${s.uniqueViewers}', 'Unique'),
            _stat(p, Icons.today_outlined, '${s.todayViews}', 'Today'),
          ],
        ),
        if (s.recentViewers.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Recent visitors', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final v in s.recentViewers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: (v.viewerId ?? '').isNotEmpty && !v.isAnonymous
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: UserChip(userId: v.viewerId!, name: v.viewerName, photo: v.viewerProfilePictureUrl, radius: 17),
                          )
                        : Row(
                            children: [
                              PersonAvatar(name: v.viewerName, photo: null, radius: 17),
                              const SizedBox(width: 8),
                              Text('Someone who preferred to stay anonymous', style: TextStyle(color: p.textMuted, fontSize: 13)),
                            ],
                          ),
                  ),
                  Text(v.viewedAt.toLocal().toString().substring(0, 16), style: TextStyle(color: p.textMuted, fontSize: 12)),
                ],
              ),
            ),
        ],
      ],
    );
  }

  void _confirmUnfollow() {
    final notifier = ref.read(_provider.notifier);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unfollow'),
        content: const Text('Stop following this person?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.palette.danger),
            onPressed: () {
              Navigator.pop(ctx);
              notifier.unfollow(widget.userId);
            },
            child: const Text('Unfollow'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(String reviewId, String targetId) {
    final notifier = ref.read(_provider.notifier);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete review'),
        content: const Text('Delete this review? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.palette.danger),
            onPressed: () {
              Navigator.pop(ctx);
              notifier.deleteReview(reviewId, targetId);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showReviewDialog(ReviewResponseDto? existing) {
    int rating = existing?.rating ?? 5;
    final comment = TextEditingController(text: existing?.comment);
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setInner) {
          final p = context.palette;
          return AlertDialog(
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
                        icon: Icon(i < rating ? Icons.star_rounded : Icons.star_outline_rounded, color: i < rating ? p.warning : p.textMuted, size: 34),
                        onPressed: () => setInner(() => rating = i + 1),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: comment,
                    decoration: const InputDecoration(hintText: 'Share your experience', border: OutlineInputBorder()),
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
                  final notifier = ref.read(_provider.notifier);
                  if (existing == null) {
                    await notifier.addReview(SocialActionRequest(
                      targetId: widget.userId,
                      targetType: 'USER',
                      rating: rating,
                      comment: comment.text.trim(),
                    ));
                  } else {
                    await notifier.updateReview(
                      existing.id,
                      widget.userId,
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
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review, required this.mine, required this.onEdit, required this.onDelete});

  final ReviewResponseDto review;
  final bool mine;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final date = '${review.createdAt.day}/${review.createdAt.month}/${review.createdAt.year}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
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
                    radius: 19,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 5; i++)
                    Icon(i < review.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 17, color: i < review.rating ? p.warning : p.outline),
                ],
              ),
            ],
          ),
          if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(review.comment!, style: TextStyle(color: p.textStrong, height: 1.5)),
          ],
          if (mine)
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                children: [
                  TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 16), label: const Text('Edit')),
                  TextButton.icon(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(foregroundColor: p.danger),
                    icon: const Icon(Icons.delete_outline, size: 16),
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
