import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart' show ChatAvatar;
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/new_chat.dart';
import 'package:material_ui/material_ui.dart';

/// Everything about a group: who is in it, who runs it and what the person can do about it. It is shown inside the
/// messenger in place of the conversation. [onClose] goes back to the conversation, and [onLeft] is called after the
/// person leaves the group so the chat can close.
class GroupInfoPage extends ConsumerStatefulWidget {
  const GroupInfoPage({super.key, required this.groupId, required this.onClose, required this.onLeft});

  final String groupId;
  final VoidCallback onClose;
  final VoidCallback onLeft;

  @override
  ConsumerState<GroupInfoPage> createState() => _GroupInfoPageState();
}

class _GroupInfoPageState extends ConsumerState<GroupInfoPage> {
  GroupDetails? _group;
  String? _error;
  bool _busy = false;

  String get _me => ref.read(userProvider).user?.id ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final g = await ref.read(messengerApiProvider).group(widget.groupId);
      if (mounted) {
        setState(() {
          _group = g;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = describeServiceError(e));
    }
  }

  Future<void> _do(Future<void> Function() job, {String? done}) async {
    setState(() => _busy = true);
    try {
      await job();
      if (done != null) Helpers.showToast(done);
      await _load();
    } catch (e) {
      Helpers.showToast(describeServiceError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _ask(String title, String initial, {int lines = 1, int max = 60}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(title),
        content: TextField(controller: c, autofocus: true, maxLines: lines, maxLength: max),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
  }

  Future<bool> _sure(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _leave(GroupDetails g) async {
    final others = g.members.where((m) => m.person.id != _me).toList();
    String? newOwner;
    final mine = g.memberOf(_me);
    if (mine != null && mine.isOwner && others.isNotEmpty) {
      newOwner = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          backgroundColor: ctx.palette.surface,
          surfaceTintColor: Colors.transparent,
          title: const Text('Who runs the group after you?'),
          children: [
            for (final m in others)
              SimpleDialogOption(onPressed: () => Navigator.of(ctx).pop(m.person.id), child: Text(m.person.name)),
          ],
        ),
      );
      if (newOwner == null) return;
    } else if (!await _sure('Leave this group?', 'You will stop getting its messages.', 'Leave')) {
      return;
    }
    try {
      await ref.read(messengerApiProvider).leave(g.id, newOwnerId: newOwner);
      if (mounted) widget.onLeft();
    } catch (e) {
      Helpers.showToast(describeServiceError(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final g = _group;
    final mine = g?.memberOf(_me);
    final iAdmin = mine?.isAdmin ?? false;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.surface,
        foregroundColor: p.textStrong,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(tooltip: 'Back to the chat', onPressed: widget.onClose, icon: const Icon(Icons.arrow_back)),
        title: const Text('Group info'),
      ),
      body: g == null
          ? Center(
              child: _error == null
                  ? CircularProgressIndicator(color: p.primary)
                  : Padding(padding: const EdgeInsets.all(24), child: Text(_error!, style: TextStyle(color: p.danger))),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 20),
                Center(child: ChatAvatar(name: g.name, photo: g.photo, radius: 44)),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    g.name,
                    style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ),
                Center(
                  child: Text(
                    '${g.members.length} ${g.members.length == 1 ? 'member' : 'members'}',
                    style: TextStyle(color: p.textMuted),
                  ),
                ),
                const SizedBox(height: 8),
                if (g.description.isNotEmpty || iAdmin)
                  ListTile(
                    leading: Icon(Icons.info_outline, color: p.textMuted),
                    title: Text(g.description.isEmpty ? 'Add a description' : g.description, style: TextStyle(color: p.textStrong)),
                    trailing: iAdmin ? Icon(Icons.edit_outlined, size: 18, color: p.textMuted) : null,
                    onTap: !iAdmin
                        ? null
                        : () async {
                            final text = await _ask('Description', g.description, lines: 3, max: 200);
                            if (text == null) return;
                            await _do(() => ref.read(messengerApiProvider).describe(g.id, text));
                          },
                  ),
                if (iAdmin)
                  ListTile(
                    leading: Icon(Icons.drive_file_rename_outline, color: p.textMuted),
                    title: const Text('Rename group'),
                    onTap: () async {
                      final text = await _ask('Group name', g.name);
                      if (text == null || text.isEmpty) return;
                      await _do(() => ref.read(messengerApiProvider).rename(g.id, text), done: 'Group renamed');
                    },
                  ),
                Divider(color: p.outline),
                ListTile(
                  title: Text(
                    'MEMBERS',
                    style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.9),
                  ),
                  trailing: iAdmin
                      ? TextButton.icon(
                          onPressed: _busy
                              ? null
                              : () async {
                                  final picked = await pickMorePeople(context, g.members.map((m) => m.person.id).toSet());
                                  if (picked == null || picked.isEmpty) return;
                                  await _do(
                                    () => ref.read(messengerApiProvider).addMembers(g.id, picked.map((e) => e.id).toList()),
                                    done: 'People added',
                                  );
                                },
                          icon: const Icon(Icons.person_add_alt_1, size: 18),
                          label: const Text('Add'),
                        )
                      : null,
                ),
                for (final m in g.members) _memberTile(g, m, iAdmin, mine),
                Divider(color: p.outline),
                ListTile(
                  leading: Icon(Icons.logout, color: p.danger),
                  title: Text('Leave group', style: TextStyle(color: p.danger, fontWeight: FontWeight.w600)),
                  onTap: _busy ? null : () => _leave(g),
                ),
              ],
            ),
    );
  }

  Widget _memberTile(GroupDetails g, GroupMember m, bool iAdmin, GroupMember? mine) {
    final p = context.palette;
    final isMe = m.person.id == _me;
    final iOwn = mine?.isOwner ?? false;
    // Admins may remove ordinary members, the owner may remove anyone, and nobody removes the owner.
    final canRemove = iAdmin && !isMe && !m.isOwner && (iOwn || !m.isAdmin);
    final canPromote = iOwn && !isMe && !m.isOwner;
    return ListTile(
      onTap: () => showPersonPreview(context, m.person.id),
      leading: ChatAvatar(name: m.person.name, photo: m.person.photo, online: m.person.online),
      title: Text(isMe ? '${m.person.name} (you)' : m.person.name, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
      subtitle: m.isAdmin ? Text(m.isOwner ? 'Owner' : 'Admin', style: TextStyle(color: p.primary, fontSize: 12)) : null,
      trailing: (canRemove || canPromote)
          ? PopupMenuButton<String>(
              onSelected: (v) async {
                final api = ref.read(messengerApiProvider);
                switch (v) {
                  case 'admin':
                    await _do(() => api.makeAdmin(g.id, m.person.id), done: '${m.person.name} is now an admin');
                  case 'demote':
                    await _do(() => api.removeAdmin(g.id, m.person.id), done: '${m.person.name} is no longer an admin');
                  case 'remove':
                    if (await _sure('Remove ${m.person.name}?', 'They will leave the group.', 'Remove')) {
                      await _do(() => api.removeMember(g.id, m.person.id), done: 'Removed');
                    }
                }
              },
              itemBuilder: (_) => [
                if (canPromote) PopupMenuItem(value: m.role == 'ADMIN' ? 'demote' : 'admin', child: Text(m.role == 'ADMIN' ? 'Remove as admin' : 'Make admin')),
                if (canRemove) const PopupMenuItem(value: 'remove', child: Text('Remove from group')),
              ],
            )
          : null,
    );
  }
}
