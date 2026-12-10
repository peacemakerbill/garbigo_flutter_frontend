import 'package:garbigo_frontend/core/navigation/open_pages.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/hero_art.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart' show personCardProvider;
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/messenger/chat_launcher.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart' show ChatPerson;
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One person on the Explore page, whichever list they came from.
class _Person {
  const _Person({required this.id, required this.name, this.photo, this.cover, this.role, this.detail});

  final String id;
  final String name;
  final String? photo;
  final String? cover;
  final String? role;
  final String? detail;

  static String _s(dynamic v) => v == null ? '' : v.toString().trim();

  factory _Person.fromJson(Map<String, dynamic> j) {
    final full = _s(j['fullName']).isNotEmpty ? _s(j['fullName']) : '${_s(j['firstName'])} ${_s(j['lastName'])}'.trim();
    final name = full.isNotEmpty
        ? full
        : (_s(j['displayName']).isNotEmpty ? _s(j['displayName']) : (_s(j['username']).isNotEmpty ? _s(j['username']) : _s(j['email'])));
    return _Person(
      id: _s(j['id']),
      name: name,
      photo: _s(j['profilePictureUrl']).isEmpty ? null : _s(j['profilePictureUrl']),
      cover: _s(j['coverPhotoUrl']).isEmpty ? null : _s(j['coverPhotoUrl']),
      role: _s(j['role']).isEmpty ? null : _s(j['role']),
      detail: _s(j['username']).isEmpty ? null : '@${_s(j['username'])}',
    );
  }
}

enum _Tab { discover, collectors, following, followers }

/// Social: find people, follow them, rate them and open their profiles. Discover lists everyone and narrows as you type.
class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  final TextEditingController _query = TextEditingController();
  _Tab _tab = _Tab.discover;
  List<_Person> _people = const [];

  /// Everyone on the platform, loaded once for Discover. Typing filters this list on the screen, with no wait.
  List<ChatPerson> _directory = const [];
  bool _directoryLoaded = false;
  bool _busy = false;
  String? _problem;
  Timer? _wait;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _typed(String value) {
    _wait?.cancel();
    if (_tab == _Tab.discover && _directoryLoaded) {
      // Everyone is already here, so the list narrows with every letter.
      setState(() => _people = _discoverList(value.trim()));
      return;
    }
    setState(() {});
    _wait = Timer(const Duration(milliseconds: 280), _load);
  }

  /// The people in [_directory] who fit [text], best match first. With nothing typed it is everyone, by name.
  List<_Person> _discoverList(String text) {
    final me = ref.read(userProvider).user?.id ?? '';
    final scored = <MapEntry<ChatPerson, int>>[
      for (final c in _directory)
        if (c.id.isNotEmpty && c.id != me) MapEntry(c, c.matchScore(text)),
    ]..removeWhere((e) => e.value == 0);
    scored.sort((a, b) => b.value != a.value
        ? b.value.compareTo(a.value)
        : a.key.tagName.toLowerCase().compareTo(b.key.tagName.toLowerCase()));
    return [
      for (final e in scored)
        _Person(
          id: e.key.id,
          name: e.key.tagName,
          photo: e.key.photo,
          detail: e.key.username.isEmpty ? null : '@${e.key.username}',
        ),
    ];
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final text = _query.text.trim();
    final me = ref.read(userProvider).user?.id ?? '';
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      var list = <_Person>[];
      switch (_tab) {
        case _Tab.discover:
          if (!_directoryLoaded) {
            _directory = await ref.read(messengerApiProvider).allPeople();
            _directoryLoaded = true;
          }
          list = _discoverList(text);
        case _Tab.collectors:
          final res = await ref.read(usersDioProvider).get('/collectors', queryParameters: {
            if (text.isNotEmpty) 'search': text,
            'active': true,
            'archived': false,
          });
          list = [
            for (final e in (res.data as List? ?? const []))
              if (e is Map) _Person.fromJson(Map<String, dynamic>.from(e)),
          ];
        case _Tab.following:
        case _Tab.followers:
          final path = _tab == _Tab.following ? '/following/$me' : '/followers/$me';
          final res = await ref.read(socialDioProvider).get(path);
          list = [
            for (final e in (res.data as List? ?? const []))
              if (e is Map) _Person.fromJson(Map<String, dynamic>.from(e)),
          ];
          if (text.isNotEmpty) {
            final needle = text.toLowerCase();
            list = list.where((p) => p.name.toLowerCase().contains(needle) || (p.detail ?? '').toLowerCase().contains(needle)).toList();
          }
      }
      if (!mounted || generation != _generation) return;
      setState(() => _people = list.where((p) => p.id.isNotEmpty && p.id != me).toList());
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _people = const [];
        _problem = failureMessage(e);
      });
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  void _switch(_Tab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _people = const [];
    });
    _load();
  }

  String get _hint {
    switch (_tab) {
      case _Tab.discover:
        return 'Search anyone by name, username or email';
      case _Tab.collectors:
        return 'Search collectors by name';
      case _Tab.following:
        return 'Search the people you follow';
      case _Tab.followers:
        return 'Search your followers';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        const PanelTitle(
          title: 'Explore people',
          subtitle: 'Find collectors and neighbours, follow them, leave a rating and start a chat.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _query,
          onChanged: _typed,
          decoration: InputDecoration(
            hintText: _hint,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _busy
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : (_query.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _query.clear();
                          _load();
                        },
                      )),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in const <(_Tab, String, IconData)>[
              (_Tab.discover, 'Discover', Icons.travel_explore),
              (_Tab.collectors, 'Collectors', Icons.local_shipping_outlined),
              (_Tab.following, 'Following', Icons.person_add_alt_1_outlined),
              (_Tab.followers, 'Followers', Icons.groups_outlined),
            ])
              ChoiceChip(
                avatar: Icon(entry.$3, size: 18, color: _tab == entry.$1 ? p.primary : p.textMuted),
                label: Text(entry.$2),
                selected: _tab == entry.$1,
                onSelected: (_) => _switch(entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_problem != null)
          ErrorPane(message: _problem!, onRetry: _load)
        else if (_people.isEmpty && !_busy)
          EmptyPane(
            title: _query.text.trim().isEmpty ? 'Nobody here yet' : 'No one matches that',
            message: _query.text.trim().isNotEmpty
                ? 'Try another spelling, or part of a name, username or email.'
                : (_tab == _Tab.following ? 'People you follow will show up here.' : 'People will show up here as they join.'),
            icon: Icons.people_outline,
          )
        else
          AdaptiveGrid(
            minTileWidth: 300,
            equalHeight: true,
            children: [for (final person in _people) _PersonCard(key: ValueKey<String>(person.id), person: person)],
          ),
      ],
    );
  }
}

class _PersonCard extends ConsumerStatefulWidget {
  const _PersonCard({super.key, required this.person});

  final _Person person;

  @override
  ConsumerState<_PersonCard> createState() => _PersonCardState();
}

class _PersonCardState extends ConsumerState<_PersonCard> {
  bool? _following;
  int _followers = 0;
  double _rating = 0;
  bool _working = false;

  _Person get person => widget.person;

  @override
  void initState() {
    super.initState();
    _loadSocial();
  }

  Future<void> _loadSocial() async {
    final dio = ref.read(socialDioProvider);
    try {
      final results = await Future.wait([
        dio.get('/is-following/${person.id}'),
        dio.get('/stats/${person.id}'),
      ]);
      final following = results[0].data;
      final stats = results[1].data;
      if (!mounted) return;
      setState(() {
        _following = following is Map ? following['following'] == true : false;
        if (stats is Map) {
          _followers = (stats['followersCount'] as num?)?.toInt() ?? 0;
          _rating = (stats['averageRating'] as num?)?.toDouble() ?? 0;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _following ??= false);
    }
  }

  Future<void> _toggleFollow() async {
    if (_working || _following == null) return;
    final dio = ref.read(socialDioProvider);
    setState(() => _working = true);
    try {
      if (_following == true) {
        await dio.delete('/follow/${person.id}');
      } else {
        await dio.post('/follow/${person.id}');
      }
      await _loadSocial();
    } catch (_) {
      // The toast from the network layer already explains it.
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _rate() async {
    final result = await showDialog<(int, String)>(
      context: context,
      builder: (_) => _RateDialog(name: person.name),
    );
    if (result == null) return;
    try {
      await ref.read(socialDioProvider).post('/review', data: {
        'targetId': person.id,
        'targetType': 'USER',
        'rating': result.$1,
        if (result.$2.trim().isNotEmpty) 'comment': result.$2.trim(),
      });
      Toaster.success('Your rating for ${person.name} is saved.');
      await _loadSocial();
    } catch (_) {
      // Explained by the network layer.
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = p.radius;
    // The people list does not carry cover photos, so each card asks for the person's profile once and keeps the answer.
    final looked = ref.watch(personCardProvider(person.id)).value;
    final cover = (looked?.cover ?? '').isNotEmpty ? looked!.cover : person.cover;
    final photo = person.photo ?? looked?.photo;
    return Panel(
      padding: EdgeInsets.zero,
      onTap: () => openProfile(context, person.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
                child: SizedBox(
                  height: 74,
                  width: double.infinity,
                  child: cover == null
                      ? const HeroBackdrop()
                      : Image.network(
                          cover,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const HeroBackdrop(),
                        ),
                ),
              ),
              Positioned(
                left: 14,
                bottom: -28,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: p.primary,
                    foregroundImage: photo == null ? null : NetworkImage(photo),
                    onForegroundImageError: photo == null ? null : (_, __) {},
                    child: Text(
                      person.name.isEmpty ? '?' : person.name[0].toUpperCase(),
                      style: TextStyle(color: p.onPrimary, fontWeight: FontWeight.w700, fontSize: 22),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textStrong,
                    fontFamily: p.displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [if (person.role != null) prettyEnum(person.role!), if (person.detail != null) person.detail!].join('  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.star_rounded, size: 18, color: p.warning),
                    const SizedBox(width: 3),
                    Text(
                      _rating > 0 ? _rating.toStringAsFixed(1) : 'No ratings',
                      style: TextStyle(color: p.textStrong, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 14),
                    Icon(Icons.people_alt_outlined, size: 17, color: p.textMuted),
                    const SizedBox(width: 4),
                    Text(
                      '$_followers ${_followers == 1 ? 'follower' : 'followers'}',
                      style: TextStyle(color: p.textMuted, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _following == true
                          ? OutlinedButton.icon(
                              onPressed: _working ? null : _toggleFollow,
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Following'),
                            )
                          : FilledButton.icon(
                              onPressed: (_working || _following == null) ? null : _toggleFollow,
                              style: FilledButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
                              icon: const Icon(Icons.person_add_alt_1, size: 18),
                              label: const Text('Follow'),
                            ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Rate',
                      onPressed: _rate,
                      icon: Icon(Icons.star_outline_rounded, color: p.warning),
                    ),
                    IconButton(
                      tooltip: 'Message',
                      onPressed: () => openChatWith(context, ref, userId: person.id, title: person.name),
                      icon: Icon(Icons.chat_bubble_outline, color: p.primary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RateDialog extends StatefulWidget {
  const _RateDialog({required this.name});

  final String name;

  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  int _stars = 5;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      title: Text('Rate ${widget.name}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i',
                    onPressed: () => setState(() => _stars = i),
                    icon: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 34, color: p.warning),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLines: 3,
              maxLength: 400,
              decoration: const InputDecoration(labelText: 'Say a little about it (optional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((_stars, _note.text)),
          style: FilledButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
          child: const Text('Save rating'),
        ),
      ],
    );
  }
}
