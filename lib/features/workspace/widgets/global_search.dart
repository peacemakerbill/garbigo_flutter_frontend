import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/dashboard_shell.dart';

/// One thing the search can open.
class _Hit {
  const _Hit({required this.title, required this.subtitle, required this.icon, required this.open, this.photo});

  final String title;
  final String subtitle;
  final IconData icon;
  final String? photo;
  final void Function(BuildContext context) open;
}

/// Opens the search window: type anything and it lists the pages and menus that match at once, and people on the platform
/// as soon as the server answers. Picking a page opens it, picking a person opens their profile.
Future<void> showGlobalSearch(
  BuildContext context, {
  required List<ShellDestination> destinations,
  required List<ShellMenu> menus,
  required ValueChanged<int> onGo,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (dialogContext) => Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 72, left: 12, right: 12),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 560),
            child: _SearchBody(destinations: destinations, menus: menus, onGo: onGo),
          ),
        ),
      ),
    ),
  );
}

class _SearchBody extends ConsumerStatefulWidget {
  const _SearchBody({required this.destinations, required this.menus, required this.onGo});

  final List<ShellDestination> destinations;
  final List<ShellMenu> menus;
  final ValueChanged<int> onGo;

  @override
  ConsumerState<_SearchBody> createState() => _SearchBodyState();
}

class _SearchBodyState extends ConsumerState<_SearchBody> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  Timer? _wait;
  int _generation = 0;
  String _query = '';
  List<_Hit> _people = const [];
  bool _searchingPeople = false;
  int _cursor = 0;

  @override
  void initState() {
    super.initState();
    // People are listed as soon as the search opens, and narrow as letters are typed.
    _searchingPeople = true;
    _wait = Timer(Duration.zero, _findPeople);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _menuNameOf(int page) {
    for (final menu in widget.menus) {
      if (menu.pages.contains(page)) return menu.label;
    }
    return '';
  }

  List<_Hit> get _pages {
    final needles = _query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final out = <_Hit>[];
    for (var i = 0; i < widget.destinations.length; i++) {
      final d = widget.destinations[i];
      final menu = _menuNameOf(i);
      final text = '${d.label} ${d.tab ?? ''} ${d.caption ?? ''} $menu'.toLowerCase();
      if (needles.isNotEmpty && !needles.every(text.contains)) continue;
      out.add(
        _Hit(
          title: d.label,
          subtitle: [if (menu.isNotEmpty && menu != d.label) menu, if (d.caption != null) d.caption!].join('  -  '),
          icon: d.icon,
          open: (context) {
            Navigator.of(context).pop();
            widget.onGo(i);
          },
        ),
      );
    }
    return out;
  }

  void _changed(String value) {
    setState(() {
      _query = value.trim();
      _cursor = 0;
    });
    _wait?.cancel();
    setState(() => _searchingPeople = true);
    _wait = Timer(Duration(milliseconds: _query.isEmpty ? 0 : 260), _findPeople);
  }

  Future<void> _findPeople() async {
    final generation = ++_generation;
    final text = _query;
    try {
      final api = ref.read(messengerApiProvider);
      final found = text.isEmpty ? await api.allPeople(size: 8) : await api.searchPeople(text);
      if (!mounted || generation != _generation) return;
      setState(() {
        _people = [
          for (final person in found.take(8))
            _Hit(
              title: person.name,
              subtitle: 'Person',
              icon: Icons.person_outline,
              photo: person.photo,
              open: (context) {
                Navigator.of(context).pop();
                showPersonPreview(context, person.id);
              },
            ),
        ];
        _searchingPeople = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _people = const [];
        _searchingPeople = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pages = _pages.take(_query.isEmpty ? 12 : 8).toList();
    final all = [...pages, ..._people];
    if (_cursor >= all.length) _cursor = all.isEmpty ? 0 : all.length - 1;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => setState(() => _cursor = all.isEmpty ? 0 : (_cursor + 1) % all.length),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => setState(() => _cursor = all.isEmpty ? 0 : (_cursor - 1 + all.length) % all.length),
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
      },
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(p.radius + 4),
          border: Border.all(color: p.outline),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 30, offset: Offset(0, 12))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              child: Row(
                children: [
                  Icon(Icons.search, color: p.textMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      autofocus: true,
                      onChanged: _changed,
                      onSubmitted: (_) {
                        if (all.isNotEmpty) all[_cursor].open(context);
                      },
                      style: TextStyle(color: p.textStrong, fontSize: 16),
                      decoration: const InputDecoration(
                        hintText: 'Search pages, menus and people',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                      ),
                    ),
                  ),
                  if (_searchingPeople)
                    const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: p.textMuted, size: 20),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: p.outline),
            Flexible(
              child: all.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        _searchingPeople ? 'Looking.' : 'Nothing matches "$_query".',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textMuted),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      children: [
                        if (pages.isNotEmpty) _label(p, 'Pages'),
                        for (var i = 0; i < pages.length; i++) _row(context, p, pages[i], i == _cursor),
                        if (_people.isNotEmpty) _label(p, 'People'),
                        for (var i = 0; i < _people.length; i++) _row(context, p, _people[i], pages.length + i == _cursor),
                      ],
                    ),
            ),
            Divider(height: 1, color: p.outline),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                'Up and down to move, Enter to open, Esc to close',
                style: TextStyle(color: p.textMuted, fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(GarbigoPalette p, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(color: p.textMuted, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9),
        ),
      );

  Widget _row(BuildContext context, GarbigoPalette p, _Hit hit, bool active) {
    return Material(
      color: active ? p.primarySoft : Colors.transparent,
      child: InkWell(
        onTap: () => hit.open(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            children: [
              if (hit.photo != null && hit.photo!.isNotEmpty)
                CircleAvatar(radius: 14, backgroundImage: NetworkImage(hit.photo!))
              else
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(8)),
                  child: Icon(hit.icon, size: 16, color: p.primary),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600, fontSize: 14.5),
                    ),
                    if (hit.subtitle.isNotEmpty)
                      Text(
                        hit.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                  ],
                ),
              ),
              if (active) Icon(Icons.keyboard_return, size: 16, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
