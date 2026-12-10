import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:material_ui/material_ui.dart';

/// Everyone the person can find, loaded once and then filtered on the screen as they type. The list is shown straight
/// away, so nobody has to guess what to type first.
final peopleDirectoryProvider = FutureProvider.autoDispose<List<ChatPerson>>((ref) {
  return ref.read(messengerApiProvider).allPeople(size: 200);
});

/// Whether [person] matches what was typed. Every word typed has to appear in the name, username or email, in any order,
/// so "jane wan" and "wanjiru@" both find Jane Wanjiru.
bool personMatches(ChatPerson person, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final haystack = [person.name, person.fullName, person.username, person.email].join(' ').toLowerCase();
  return words.every(haystack.contains);
}

/// Pick a person by typing any part of their name, username or email. The whole list is on show until something is typed,
/// then it narrows with each letter. The choice is shown as a card with the picture, name, username and email, and a tap
/// on the card opens their profile.
///
/// [selected] and [onSelected] make it controlled, so the screen decides when to clear it. With [allowEmail] a typed email
/// that matches nobody can still be used, as a person with no id.
class PersonSearchField extends ConsumerStatefulWidget {
  const PersonSearchField({
    super.key,
    required this.selected,
    required this.onSelected,
    this.label = 'Find a person',
    this.hint = 'Name, username or email',
    this.allowEmail = false,
    this.errorText,
    this.visibleRows = 4,
  });

  final ChatPerson? selected;
  final ValueChanged<ChatPerson?> onSelected;
  final String label;
  final String hint;
  final bool allowEmail;
  final String? errorText;

  /// How many people show before the list scrolls. The rest are reached by scrolling, so the list never grows tall.
  final int visibleRows;

  @override
  ConsumerState<PersonSearchField> createState() => _PersonSearchFieldState();
}

class _PersonSearchFieldState extends ConsumerState<PersonSearchField> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  List<ChatPerson> _remote = const [];
  Timer? _wait;
  String _asked = '';

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _typed(String value) {
    setState(() {});
    _wait?.cancel();
    final text = value.trim();
    if (text.isEmpty) {
      setState(() => _remote = const []);
      return;
    }
    // The first page of people is already on the screen. This also asks the server, so people beyond it are found.
    _wait = Timer(const Duration(milliseconds: 300), () => _askServer(text));
  }

  Future<void> _askServer(String text) async {
    _asked = text;
    try {
      final found = await ref.read(messengerApiProvider).searchPeople(text);
      if (!mounted || _asked != text) return;
      setState(() => _remote = found);
    } catch (_) {
      // The list already on the screen still works without the server's help.
    }
  }

  List<ChatPerson> _visible(List<ChatPerson> all) {
    final text = _query.text.trim();
    final local = all.where((e) => personMatches(e, text)).toList();
    if (text.isEmpty) return local;
    final seen = local.map((e) => e.id).toSet();
    return [...local, ..._remote.where((e) => !seen.contains(e.id))];
  }

  void _pick(ChatPerson person) {
    _query.clear();
    setState(() => _remote = const []);
    widget.onSelected(person);
  }

  void _useEmail(String email) {
    _query.clear();
    widget.onSelected(ChatPerson(id: '', name: email, email: email));
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    if (selected != null) return _Chosen(person: selected, onClear: () => widget.onSelected(null));

    final p = context.palette;
    final directory = ref.watch(peopleDirectoryProvider);
    final typed = _query.text.trim();
    final people = directory.value == null ? <ChatPerson>[] : _visible(directory.value!);
    final looksLikeEmail = widget.allowEmail && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(typed);
    final hasListed = people.any((e) => e.email.toLowerCase() == typed.toLowerCase());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _query,
          onChanged: _typed,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
            errorText: widget.errorText,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: typed.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _query.clear();
                      _typed('');
                    },
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: BoxConstraints(maxHeight: widget.visibleRows * _rowHeight + 8),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(4.0, 14.0).toDouble()),
            border: Border.all(color: p.outline),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(4.0, 14.0).toDouble()),
            child: directory.isLoading
                ? const Padding(
                    padding: EdgeInsets.all(22),
                    child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))),
                  )
                : Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    child: ListView(
                    controller: _scroll,
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    children: [
                      if (looksLikeEmail && !hasListed)
                        _Row(
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: p.primarySoft,
                            child: Icon(Icons.alternate_email, size: 17, color: p.primary),
                          ),
                          title: 'Use $typed',
                          subtitle: 'Send to this email',
                          onTap: () => _useEmail(typed),
                        ),
                      for (final person in people)
                        _Row(
                          leading: PersonAvatar(name: person.name, photo: person.photo, radius: 18),
                          title: person.name,
                          subtitle: _detail(person),
                          onTap: () => _pick(person),
                        ),
                      if (people.isEmpty && !(looksLikeEmail && !hasListed))
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            directory.hasError
                                ? 'The list of people could not be loaded. Try again in a moment.'
                                : (typed.isEmpty ? 'No one to show yet.' : 'No one matches "$typed".'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textMuted, fontSize: 13),
                          ),
                        ),
                    ],
                  ),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Every row is this tall, so the list can show exactly the number of people asked for before it scrolls.
const double _rowHeight = 56;

String _detail(ChatPerson person) {
  return [
    if (person.username.isNotEmpty) '@${person.username}',
    if (person.email.isNotEmpty) person.email,
  ].join('  ·  ');
}

class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, required this.subtitle, required this.onTap});

  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: _rowHeight,
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textStrong, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// The person who was picked, with a button to pick someone else. Tapping the card opens their profile.
class _Chosen extends StatelessWidget {
  const _Chosen({required this.person, required this.onClear});

  final ChatPerson person;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular((p.radius * 0.7).clamp(4.0, 14.0).toDouble());
    return Container(
      decoration: BoxDecoration(
        color: tint(p.primary, 0.07),
        borderRadius: radius,
        border: Border.all(color: tint(p.primary, 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: radius,
              onTap: person.id.isEmpty ? null : () => showPersonPreview(context, person.id),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    PersonAvatar(name: person.name, photo: person.photo, radius: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            person.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textStrong, fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                          if (_detail(person).isNotEmpty && person.id.isNotEmpty)
                            Text(
                              _detail(person),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.textMuted, fontSize: 12.5),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Choose someone else',
            onPressed: onClear,
            icon: Icon(Icons.close, color: p.textMuted),
          ),
        ],
      ),
    );
  }
}
