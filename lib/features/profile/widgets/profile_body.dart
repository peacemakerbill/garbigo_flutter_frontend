import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/theme_picker.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart' show Pill;
import 'package:garbigo_frontend/features/auth/models/user_model.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/profile/providers/profile_provider.dart';
import 'package:garbigo_frontend/features/profile/providers/profile_view_provider.dart';
import 'package:garbigo_frontend/features/profile/screens/widgets/full_viewers_dialog.dart';
import 'package:garbigo_frontend/features/social/models/user_summary_dto.dart';
import 'package:garbigo_frontend/features/social/providers/social_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart' show OwnerIs, SafaricomNameCheck;
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart' show confirmDialog;
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

String _words(String raw) {
  if (raw.isEmpty) return raw;
  return raw
      .toLowerCase()
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

/// The signed in person's own profile, in the colours and type of the chosen theme. It opens with a banner and a large
/// picture, shows how complete the profile is, then numbers, details, who has been looking, and account shortcuts.
/// It is shown inside the workspace under Account and also as the full page at /profile.
class ProfileBody extends ConsumerStatefulWidget {
  const ProfileBody({super.key});

  @override
  ConsumerState<ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends ConsumerState<ProfileBody> {
  bool _editing = false;

  late final TextEditingController _first = TextEditingController();
  late final TextEditingController _middle = TextEditingController();
  late final TextEditingController _last = TextEditingController();
  late final TextEditingController _phone = TextEditingController();
  late final TextEditingController _address = TextEditingController();
  late final TextEditingController _waste = TextEditingController();
  late final TextEditingController _schedule = TextEditingController();

  @override
  void initState() {
    super.initState();
    _sync(ref.read(userProvider).user);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in [_first, _middle, _last, _phone, _address, _waste, _schedule]) {
      c.dispose();
    }
    super.dispose();
  }

  void _sync(UserModel? user) {
    _first.text = user?.firstName ?? '';
    _middle.text = user?.middleName ?? '';
    _last.text = user?.lastName ?? '';
    _phone.text = user?.phoneNumber ?? '';
    _address.text = user?.homeAddress ?? '';
    _waste.text = user?.wastePreferences ?? '';
    _schedule.text = user?.collectionSchedule ?? '';
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      await ref.read(userProvider.notifier).fetchCurrentUser();
      final user = ref.read(userProvider).user;
      if (user == null || !mounted) return;
      if (!_editing) _sync(user);
      ref.read(socialProvider(user.id).notifier).refreshAll(user.id);
      ref.read(profileViewProvider.notifier).loadProfileViews();
    } catch (_) {
      if (mounted) Helpers.showToast('Could not load your profile', isError: true);
    }
  }

  Future<void> _pickPicture() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    if (image != null && mounted) {
      await ref.read(profileProvider.notifier).updateProfilePicture(image);
    }
  }

  Future<void> _pickCover() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2000,
      maxHeight: 1000,
    );
    if (image != null && mounted) {
      await ref.read(profileProvider.notifier).updateCoverPhoto(image);
    }
  }

  Future<void> _removeCover() async {
    final ok = await confirmDialog(
      context,
      title: 'Remove cover photo',
      message: 'Your profile goes back to the plain cover.',
      danger: true,
    );
    if (ok && mounted) await ref.read(profileProvider.notifier).removeCoverPhoto();
  }

  Future<void> _save() async {
    final data = <String, dynamic>{
      'firstName': _first.text.trim(),
      'middleName': _middle.text.trim(),
      'lastName': _last.text.trim(),
      'phoneNumber': _phone.text.trim(),
      'homeAddress': _address.text.trim(),
      'wastePreferences': _waste.text.trim(),
      'collectionSchedule': _schedule.text.trim(),
    };
    data.removeWhere((key, value) => value.toString().isEmpty);
    if (data.isEmpty) {
      Helpers.showToast('Nothing to save yet');
      return;
    }
    await ref.read(profileProvider.notifier).updateProfileData(data);
    if (!mounted) return;
    _sync(ref.read(userProvider).user);
    setState(() => _editing = false);
  }

  void _cancel() {
    _sync(ref.read(userProvider).user);
    setState(() => _editing = false);
  }

  List<String> _missing(UserModel user) {
    return [
      if (user.profilePictureUrl.isEmpty) 'a profile picture',
      if (user.firstName.isEmpty) 'your first name',
      if (user.lastName.isEmpty) 'your last name',
      if (user.phoneNumber.isEmpty) 'a phone number',
      if (user.homeAddress.isEmpty) 'your address',
      if (!user.verified) 'account verification',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = ref.watch(userProvider).user;
    final saving = ref.watch(profileProvider).isLoading;
    final views = ref.watch(profileViewProvider);
    final social = user == null ? null : ref.watch(socialProvider(user.id));

    if (user == null) return const LoadingPane();

    final missing = _missing(user);
    const total = 6;
    final done = total - missing.length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(
                    user: user,
                    editing: _editing,
                    busy: saving,
                    onPicture: _pickPicture,
                    onCover: _pickCover,
                    onRemoveCover: _removeCover,
                    onEdit: () => setState(() => _editing = true),
                  ),
                  if (missing.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _Completeness(
                      done: done,
                      total: total,
                      missing: missing,
                      onFinish: () => setState(() => _editing = true),
                    ),
                  ],
                  const SizedBox(height: 14),
                  AdaptiveGrid(
                    minTileWidth: 170,
                    children: [
                      StatTile(
                        label: 'Profile views',
                        value: '${views.stats?['totalViews'] ?? 0}',
                        icon: Icons.visibility_outlined,
                        caption: '${views.stats?['todayViews'] ?? 0} today',
                      ),
                      StatTile(
                        label: 'Unique viewers',
                        value: '${views.stats?['uniqueViewers'] ?? 0}',
                        icon: Icons.groups_outlined,
                        tone: p.secondary,
                      ),
                      StatTile(
                        label: 'Followers',
                        value: '${social?.stats?.followersCount ?? 0}',
                        icon: Icons.person_add_alt_outlined,
                        caption: '${social?.stats?.followingCount ?? 0} following',
                        tone: p.tertiary,
                      ),
                      StatTile(
                        label: 'Rating',
                        value: (social?.stats?.averageRating ?? 0) == 0
                            ? 'None'
                            : (social!.stats!.averageRating).toStringAsFixed(1),
                        icon: Icons.star_outline,
                        caption: '${social?.stats?.likesCount ?? 0} likes',
                        tone: p.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Details(
                    user: user,
                    editing: _editing,
                    busy: saving,
                    first: _first,
                    middle: _middle,
                    last: _last,
                    phone: _phone,
                    address: _address,
                    waste: _waste,
                    schedule: _schedule,
                    onSave: _save,
                    onCancel: _cancel,
                  ),
                  const SizedBox(height: 14),
                  _Viewers(
                    loading: views.isLoading,
                    viewedMe: views.whoViewedMe,
                    iViewed: views.whoIViewed,
                  ),
                  const SizedBox(height: 14),
                  const _Shortcuts(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.user,
    required this.editing,
    required this.busy,
    required this.onPicture,
    required this.onCover,
    required this.onRemoveCover,
    required this.onEdit,
  });

  final UserModel user;
  final bool editing;
  final bool busy;
  final VoidCallback onPicture;
  final VoidCallback onCover;
  final VoidCallback onRemoveCover;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = [user.firstName, user.lastName].where((s) => s.isNotEmpty).join(' ');
    const coverHeight = 148.0;
    const avatar = 104.0;
    final radius = p.radius;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: coverHeight + avatar / 2,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: coverHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(
                        painter: _CoverPainter(base: p.hero, ink: p.onHero, accent: p.primary),
                      ),
                      if (user.coverPhotoUrl.isNotEmpty)
                        Image.network(
                          user.coverPhotoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Row(
                          children: [
                            _CoverButton(
                              icon: Icons.photo_camera_outlined,
                              label: user.coverPhotoUrl.isEmpty ? 'Add cover' : 'Change cover',
                              onTap: busy ? null : onCover,
                            ),
                            if (user.coverPhotoUrl.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              _CoverButton(
                                icon: Icons.delete_outline,
                                label: 'Remove',
                                onTap: busy ? null : onRemoveCover,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 22,
                  top: coverHeight - avatar / 2,
                  child: GestureDetector(
                    onTap: onPicture,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: avatar,
                          height: avatar,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.surface,
                            border: Border.all(color: p.surface, width: 4),
                          ),
                          child: CircleAvatar(
                            backgroundColor: p.primarySoft,
                            foregroundImage: user.profilePictureUrl.isNotEmpty
                                ? NetworkImage(user.profilePictureUrl)
                                : null,
                            onForegroundImageError:
                                user.profilePictureUrl.isNotEmpty ? (_, __) {} : null,
                            child: Icon(Icons.person, size: 52, color: p.primary),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 2,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: p.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.surface, width: 2),
                            ),
                            child: busy
                                ? Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary),
                                  )
                                : Icon(Icons.camera_alt_outlined, size: 16, color: p.onPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? user.username : name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textStrong,
                          fontFamily: p.displayFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 25,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text('@${user.username}', style: TextStyle(color: p.textMuted, fontSize: 14)),
                      if (user.email.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(user.email, style: TextStyle(color: p.textMuted, fontSize: 13)),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Pill(_words(user.role), color: p.primary),
                          Pill(
                            user.verified ? 'Verified' : 'Not verified',
                            color: user.verified ? p.success : p.warning,
                          ),
                          if (!user.active) Pill('Inactive', color: p.danger),
                          if (user.archived) Pill('Archived', color: p.textMuted),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!editing)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 4),
                    child: FilledButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Flat shapes behind the picture: the theme's hero colour with a few soft rings and a row of tilted tiles.
class _CoverButton extends StatelessWidget {
  const _CoverButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: Colors.white),
              const SizedBox(width: 5),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter({required this.base, required this.ink, required this.accent});

  final Color base;
  final Color ink;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final soft = Paint()..color = ink.withValues(alpha: 0.08);
    final ring = Paint()
      ..color = ink.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.18), size.height * 0.62, soft);
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.18), size.height * 0.9, ring);
    canvas.drawCircle(Offset(size.width * 0.12, size.height * 1.05), size.height * 0.55, soft);
    final tile = Paint()..color = ink.withValues(alpha: 0.1);
    for (var i = 0; i < 5; i++) {
      canvas.save();
      canvas.translate(size.width * (0.42 + i * 0.07), size.height * (0.28 + (i.isEven ? 0.0 : 0.16)));
      canvas.rotate(0.4 + i * 0.2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 26, 26), const Radius.circular(6)),
        tile,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CoverPainter old) =>
      old.base != base || old.ink != ink || old.accent != accent;
}

class _Completeness extends StatelessWidget {
  const _Completeness({
    required this.done,
    required this.total,
    required this.missing,
    required this.onFinish,
  });

  final int done;
  final int total;
  final List<String> missing;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final percent = (done * 100 / total).round();
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your profile is $percent% complete',
                  style: TextStyle(
                    color: p.textStrong,
                    fontFamily: p.displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              TextButton(onPressed: onFinish, child: const Text('Finish')),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: done / total,
              minHeight: 8,
              color: p.primary,
              backgroundColor: p.primarySoft,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Still to add: ${missing.join(', ')}.',
            style: TextStyle(color: p.textMuted, fontSize: 13, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.user,
    required this.editing,
    required this.busy,
    required this.first,
    required this.middle,
    required this.last,
    required this.phone,
    required this.address,
    required this.waste,
    required this.schedule,
    required this.onSave,
    required this.onCancel,
  });

  final UserModel user;
  final bool editing;
  final bool busy;
  final TextEditingController first;
  final TextEditingController middle;
  final TextEditingController last;
  final TextEditingController phone;
  final TextEditingController address;
  final TextEditingController waste;
  final TextEditingController schedule;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final fields = <_Field>[
      _Field('First name', user.firstName, first, Icons.badge_outlined),
      _Field('Middle name', user.middleName, middle, Icons.badge_outlined),
      _Field('Last name', user.lastName, last, Icons.badge_outlined),
      _Field('Phone number', user.phoneNumber, phone, Icons.phone_outlined, keyboard: TextInputType.phone),
      _Field('Home address', user.homeAddress, address, Icons.home_outlined),
      _Field('Waste preferences', user.wastePreferences, waste, Icons.recycling),
      _Field('Collection schedule', user.collectionSchedule, schedule, Icons.event_repeat_outlined),
    ];
    final p = context.palette;
    return Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(editing ? 'Edit your details' : 'Details'),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, box) {
              final twoColumns = box.maxWidth >= 640;
              final width = twoColumns ? (box.maxWidth - 16) / 2 : box.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: editing ? 14 : 6,
                children: [
                  for (final field in fields)
                    SizedBox(
                      width: width,
                      child: editing ? _editor(field) : _reader(context, field),
                    ),
                ],
              );
            },
          ),
          if (editing) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: busy ? null : onCancel,
                  child: Text('Cancel', style: TextStyle(color: p.textMuted)),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: busy ? null : onSave,
                  icon: busy
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary),
                        )
                      : const Icon(Icons.check, size: 18),
                  label: const Text('Save changes'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _editor(_Field field) {
    final isPhone = field.keyboard == TextInputType.phone;
    final box = TextField(
      controller: field.controller,
      keyboardType: field.keyboard,
      decoration: InputDecoration(
        labelText: field.label,
        prefixIcon: isPhone ? PhoneCountryButton(controller: field.controller) : Icon(field.icon, size: 19),
      ),
    );
    if (!isPhone) return box;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        box,
        SafaricomNameCheck(controller: field.controller, ownerIs: OwnerIs.you),
      ],
    );
  }

  Widget _reader(BuildContext context, _Field field) {
    final p = context.palette;
    final empty = field.value.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.primarySoft,
              borderRadius: BorderRadius.circular((p.radius * 0.5).clamp(2.0, 10.0).toDouble()),
            ),
            child: Icon(field.icon, size: 18, color: p.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  field.label.toUpperCase(),
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  empty ? 'Not added yet' : field.value,
                  style: TextStyle(
                    color: empty ? p.textMuted : p.textStrong,
                    fontSize: 14.5,
                    height: 1.3,
                    fontStyle: empty ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Field {
  const _Field(this.label, this.value, this.controller, this.icon, {this.keyboard});

  final String label;
  final String value;
  final TextEditingController controller;
  final IconData icon;
  final TextInputType? keyboard;
}

class _Viewers extends StatelessWidget {
  const _Viewers({required this.loading, required this.viewedMe, required this.iViewed});

  final bool loading;
  final List<UserSummaryDto> viewedMe;
  final List<UserSummaryDto> iViewed;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Profile visits'),
          if (loading)
            const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
          else
            LayoutBuilder(
              builder: (context, box) {
                final twoColumns = box.maxWidth >= 640;
                final width = twoColumns ? (box.maxWidth - 24) / 2 : box.maxWidth;
                return Wrap(
                  spacing: 24,
                  runSpacing: 16,
                  children: [
                    SizedBox(width: width, child: _Group(title: 'Who viewed me', users: viewedMe)),
                    SizedBox(width: width, child: _Group(title: 'Who I viewed', users: iViewed)),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.users});

  final String title;
  final List<UserSummaryDto> users;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shown = users.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700, fontSize: 14.5)),
        const SizedBox(height: 6),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Nobody yet', style: TextStyle(color: p.textMuted, fontSize: 13)),
          )
        else
          for (final person in shown)
            InkWell(
              onTap: () => openProfile(context, person.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: p.primarySoft,
                      foregroundImage: (person.profilePictureUrl ?? '').isNotEmpty
                          ? NetworkImage(person.profilePictureUrl!)
                          : null,
                      onForegroundImageError:
                          (person.profilePictureUrl ?? '').isNotEmpty ? (_, __) {} : null,
                      child: Icon(Icons.person, size: 18, color: p.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (person.fullName ?? '${person.firstName ?? ''} ${person.lastName ?? ''}').trim().isEmpty
                                ? (person.username ?? 'Someone')
                                : (person.fullName ?? '${person.firstName ?? ''} ${person.lastName ?? ''}').trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                          Text(
                            '@${person.username ?? 'user'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        if (users.length > shown.length)
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => FullViewersDialog(title: title, users: users),
            ),
            child: Text('Show all ${users.length}'),
          ),
      ],
    );
  }
}

class _Shortcuts extends ConsumerWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final role = (ref.watch(userProvider).user?.role ?? '').toUpperCase();
    final staff = const {'ADMIN', 'SUPPORT', 'OPERATIONS', 'FINANCE'}.contains(role);
    Widget action(IconData icon, String label, VoidCallback onTap, {Color? tone}) {
      final color = tone ?? p.textStrong;
      return OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: tone ?? p.primary),
        label: Text(label, style: TextStyle(color: color)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: p.outline),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      );
    }

    return Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Account'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              action(Icons.palette_outlined, 'Appearance', () => showThemePicker(context)),
              if (!staff) action(Icons.account_balance_wallet_outlined, 'Wallet', () => openWallet(context)),
              action(
                Icons.logout,
                'Sign out',
                () => Helpers.showLogoutDialog(context, () => ref.read(authProvider.notifier).logout()),
                tone: p.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
