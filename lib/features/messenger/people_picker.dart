import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart' show ChatAvatar;
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:material_ui/material_ui.dart';

/// Search for people and tick the ones wanted. With [single] a tap picks one person and closes. [exclude] hides people
/// who are already there, such as the members of a group when adding more.
Future<List<ChatPerson>?> pickPeople(
  BuildContext context, {
  required String title,
  required String action,
  bool single = false,
  Set<String> exclude = const {},
}) {
  return showDialog<List<ChatPerson>>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: context.palette.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.palette.radius + 4)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 620),
        child: _PeoplePicker(title: title, action: action, single: single, exclude: exclude),
      ),
    ),
  );
}

class _PeoplePicker extends ConsumerStatefulWidget {
  const _PeoplePicker({required this.title, required this.action, required this.single, required this.exclude});

  final String title;
  final String action;
  final bool single;
  final Set<String> exclude;

  @override
  ConsumerState<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends ConsumerState<_PeoplePicker> {
  final _query = TextEditingController();
  final Map<String, ChatPerson> _chosen = {};
  List<ChatPerson> _found = const [];
  bool _busy = false;
  String? _problem;
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _typed(String value) {
    _wait?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _found = const [];
        _problem = null;
      });
      return;
    }
    _wait = Timer(const Duration(milliseconds: 350), () => _search(value.trim()));
  }

  Future<void> _search(String value) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final me = ref.read(userProvider).user?.id ?? '';
      final people = await ref.read(messengerApiProvider).searchPeople(value);
      if (!mounted || _query.text.trim() != value) return;
      setState(() => _found = people.where((e) => e.id != me && !widget.exclude.contains(e.id)).toList());
    } catch (e) {
      if (mounted) setState(() => _problem = describeServiceError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.surface,
        foregroundColor: p.textStrong,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
        title: Text(widget.title),
        actions: [
          if (!widget.single)
            TextButton(
              onPressed: _chosen.isEmpty ? null : () => Navigator.of(context).pop(_chosen.values.toList()),
              child: Text(_chosen.isEmpty ? widget.action : '${widget.action} (${_chosen.length})'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _query,
              autofocus: true,
              onChanged: _typed,
              decoration: InputDecoration(
                hintText: 'Search by name, username or email',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _busy
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : null,
              ),
            ),
          ),
          if (_chosen.isNotEmpty)
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final person in _chosen.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: InputChip(
                        label: Text(person.name),
                        avatar: ChatAvatar(name: person.name, photo: person.photo, radius: 12),
                        onDeleted: () => setState(() => _chosen.remove(person.id)),
                      ),
                    ),
                ],
              ),
            ),
          if (_problem != null)
            Padding(padding: const EdgeInsets.all(16), child: Text(_problem!, style: TextStyle(color: p.danger))),
          Expanded(
            child: _found.isEmpty
                ? Center(
                    child: Text(
                      _query.text.trim().length < 2 ? 'Type at least two letters.' : (_busy ? '' : 'Nobody found.'),
                      style: TextStyle(color: p.textMuted),
                    ),
                  )
                : ListView.builder(
                    itemCount: _found.length,
                    itemBuilder: (context, i) {
                      final person = _found[i];
                      final on = _chosen.containsKey(person.id);
                      return ListTile(
                        leading: ChatAvatar(name: person.name, photo: person.photo, online: person.online),
                        title: Text(person.name, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
                        trailing: widget.single
                            ? null
                            : Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, color: on ? p.primary : p.textMuted),
                        onTap: () {
                          if (widget.single) {
                            Navigator.of(context).pop([person]);
                            return;
                          }
                          setState(() => on ? _chosen.remove(person.id) : _chosen[person.id] = person);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
