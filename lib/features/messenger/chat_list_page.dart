import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/admin/messenger_admin_page.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/calls/call_providers.dart';
import 'package:garbigo_frontend/features/calls/calls_page.dart';
import 'package:garbigo_frontend/features/messenger/conversation_pane.dart';
import 'package:garbigo_frontend/features/messenger/group_info_page.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/messenger_state.dart';
import 'package:garbigo_frontend/features/messenger/new_chat.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

export 'package:garbigo_frontend/features/messenger/messenger_common.dart' show ChatAvatar, initialsOf;

/// The messenger. On a wide screen the chat list sits on the left and the open conversation on the right, both inside the
/// page, so the menus around them stay where they are. On a phone it shows the list, and a conversation replaces it with
/// a back arrow.
class ChatListPage extends ConsumerWidget {
  const ChatListPage({super.key});

  static const double _wide = 840;

  void _open(WidgetRef ref, ChatSummary c, {bool info = false}) {
    ref.read(openChatProvider.notifier).state = OpenChat.of(c);
    ref.read(chatInfoOpenProvider.notifier).state = info;
    ref.read(chatsProvider.notifier).markedRead(c.id);
  }

  void _close(WidgetRef ref) {
    ref.read(openChatProvider.notifier).state = null;
    ref.read(chatInfoOpenProvider.notifier).state = false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final open = ref.watch(openChatProvider);
    final info = ref.watch(chatInfoOpenProvider);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= _wide;
        final height = box.maxHeight.isFinite ? box.maxHeight : 640.0;
        final list = ChatListPane(selectedId: open?.id, onOpen: (c) => _open(ref, c), onOpenInfo: (c) => _open(ref, c, info: true));

        Widget right() {
          if (open == null) return _Placeholder(wide: wide);
          if (info && open.groupId != null) {
            return GroupInfoPage(
              key: ValueKey('info-${open.groupId}'),
              groupId: open.groupId!,
              onClose: () => ref.read(chatInfoOpenProvider.notifier).state = false,
              onLeft: () {
                ref.read(chatsProvider.notifier).load(quiet: true);
                _close(ref);
              },
            );
          }
          return ConversationPane(key: ValueKey(open.id), chat: open, showBack: !wide, onBack: () => _close(ref));
        }

        if (!wide) {
          return SizedBox(height: height, child: open == null ? list : right());
        }
        return SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(p.radius + 2),
                border: Border.all(color: p.outline),
              ),
              child: Row(
                children: [
                  SizedBox(width: box.maxWidth >= 1100 ? 380 : 330, child: list),
                  VerticalDivider(width: 1, color: p.outline),
                  Expanded(child: right()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      color: p.background,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: p.primarySoft, shape: BoxShape.circle),
            child: Icon(Icons.forum_outlined, size: 40, color: p.primary),
          ),
          const SizedBox(height: 16),
          Text('Your messages', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Pick a conversation on the left, or start a new one.\nPhotos, files, places and @tags all work here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

enum _Filter {
  all('All'),
  unread('Unread'),
  groups('Groups'),
  people('People');

  const _Filter(this.label);

  final String label;
}

/// The list of conversations: search, filters, and a menu on every row to mark it read or unread, see the person or
/// group, or delete the chat.
class ChatListPane extends ConsumerStatefulWidget {
  const ChatListPane({super.key, required this.selectedId, required this.onOpen, required this.onOpenInfo});

  final String? selectedId;
  final void Function(ChatSummary chat) onOpen;
  final void Function(ChatSummary chat) onOpenInfo;

  @override
  ConsumerState<ChatListPane> createState() => _ChatListPaneState();
}

class _ChatListPaneState extends ConsumerState<ChatListPane> {
  final TextEditingController _search = TextEditingController();
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _menu(ChatSummary c, Offset at) async {
    final p = context.palette;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      position: RelativeRect.fromRect(Rect.fromLTWH(at.dx, at.dy, 1, 1), Offset.zero & overlay.size),
      items: [
        PopupMenuItem(
          value: c.isUnread ? 'read' : 'unread',
          child: ListTile(dense: true, leading: Icon(c.isUnread ? Icons.mark_chat_read_outlined : Icons.mark_chat_unread_outlined), title: Text(c.isUnread ? 'Mark as read' : 'Mark as unread')),
        ),
        PopupMenuItem(
          value: 'info',
          child: ListTile(dense: true, leading: Icon(c.isGroup ? Icons.info_outline : Icons.person_outline), title: Text(c.isGroup ? 'Group info' : 'View profile')),
        ),
        if (!c.isGroup)
          PopupMenuItem(
            value: 'delete',
            child: ListTile(dense: true, leading: Icon(Icons.delete_outline, color: p.danger), title: Text('Delete chat', style: TextStyle(color: p.danger))),
          ),
      ],
    );
    if (choice == null || !mounted) return;
    final chats = ref.read(chatsProvider.notifier);
    switch (choice) {
      case 'read':
        await chats.markRead(c.id);
      case 'unread':
        try {
          await chats.markUnread(c.id);
        } catch (e) {
          Toaster.error(describeServiceError(e));
          chats.load(quiet: true);
        }
      case 'info':
        if (c.isGroup) {
          widget.onOpenInfo(c);
        } else if ((c.otherUserId ?? '').isNotEmpty) {
          showPersonPreview(context, c.otherUserId!);
        }
      case 'delete':
        await _delete(c);
    }
  }

  Future<void> _delete(ChatSummary c) async {
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Delete chat with ${c.title}?'),
        content: const Text('It is removed from your list only. The other person keeps their copy, and the chat comes back if either of you writes again.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete chat')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(chatsProvider.notifier).delete(c.id);
      Toaster.success('Chat deleted.');
    } catch (e) {
      Toaster.error(describeServiceError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(chatsProvider);
    final me = ref.watch(userProvider).user?.id ?? '';
    final isAdmin = ref.watch(callSettingsProvider.select((s) => s.valueOrNull?.canManage ?? false));
    if (state.loading && state.chats == null) return const LoadingPane();
    if (state.error != null && state.chats == null) {
      return ErrorPane(message: state.error!, onRetry: () => ref.read(chatsProvider.notifier).load());
    }
    final all = state.chats ?? const <ChatSummary>[];
    final needle = _search.text.trim().toLowerCase();
    final chats = all.where((c) {
      if (needle.isNotEmpty && !c.title.toLowerCase().contains(needle) && !c.preview.toLowerCase().contains(needle)) return false;
      return switch (_filter) {
        _Filter.all => true,
        _Filter.unread => c.isUnread,
        _Filter.groups => c.isGroup,
        _Filter.people => !c.isGroup,
      };
    }).toList();
    final unreadChats = all.where((c) => c.isUnread).length;
    return Container(
      color: p.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
            child: Row(
              children: [
                Expanded(child: Text('Messenger', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 20, fontWeight: FontWeight.w800))),
                if (isAdmin)
                  IconButton(
                    tooltip: 'Messenger settings',
                    onPressed: () => openMessengerAdmin(context),
                    icon: Icon(Icons.settings_outlined, color: p.textMuted),
                  ),
                IconButton(
                  tooltip: 'Calls',
                  onPressed: () => openCalls(context),
                  icon: Icon(Icons.call_outlined, color: p.textMuted),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    await startNewChat(context, ref);
                    ref.read(chatsProvider.notifier).load(quiet: true);
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('New'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search chats',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                suffixIcon: _search.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(_search.clear)),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: ChoiceChip(
                      label: Text(f == _Filter.unread && unreadChats > 0 ? '${f.label} ($unreadChats)' : f.label),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: p.outline),
          Expanded(
            child: all.isEmpty
                ? const EmptyPane(
                    title: 'No conversations yet',
                    message: 'Tap New to message someone or start a group. A chat also opens here when a collector is assigned to your pickup.',
                    icon: Icons.chat_bubble_outline,
                  )
                : chats.isEmpty
                    ? const EmptyPane(title: 'Nothing matches', message: 'Try another word or filter.', icon: Icons.search_off)
                    : RefreshIndicator(
                        onRefresh: () => ref.read(chatsProvider.notifier).load(quiet: true),
                        child: ListView.builder(
                          itemCount: chats.length,
                          itemBuilder: (context, i) => _Row(
                            chat: chats[i],
                            me: me,
                            selected: chats[i].id == widget.selectedId,
                            typing: state.typing[chats[i].id] != null && state.typing[chats[i].id] != me,
                            onTap: () => widget.onOpen(chats[i]),
                            onAvatar: () {
                              final c = chats[i];
                              if (c.isGroup) {
                                widget.onOpenInfo(c);
                              } else if ((c.otherUserId ?? '').isNotEmpty) {
                                showPersonPreview(context, c.otherUserId!);
                              }
                            },
                            onMenu: (at) => _menu(chats[i], at),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({required this.chat, required this.me, required this.selected, required this.typing, required this.onTap, required this.onAvatar, required this.onMenu});

  final ChatSummary chat;
  final String me;
  final bool selected;
  final bool typing;
  final VoidCallback onTap;
  final VoidCallback onAvatar;
  final void Function(Offset at) onMenu;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = widget.chat;
    final unread = c.isUnread;
    final mineLast = c.lastSenderId == widget.me && c.preview.isNotEmpty;
    final prefix = (c.isGroup && c.preview.isNotEmpty && !mineLast && c.lastSenderName.isNotEmpty) ? '${c.lastSenderName.split(' ').first}: ' : '';
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onSecondaryTapDown: (d) => widget.onMenu(d.globalPosition),
        onLongPressStart: (d) => widget.onMenu(d.globalPosition),
        child: Material(
          color: widget.selected ? p.primarySoft : (_hover ? p.surfaceAlt : Colors.transparent),
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  GestureDetector(onTap: widget.onAvatar, child: MouseRegion(cursor: SystemMouseCursors.click, child: ChatAvatar(name: c.title, photo: c.photo, online: c.online, radius: 24))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (c.isGroup) Padding(padding: const EdgeInsets.only(right: 5), child: Icon(Icons.group, size: 15, color: p.textMuted)),
                            Expanded(
                              child: Text(
                                c.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: p.textStrong, fontWeight: unread ? FontWeight.w800 : FontWeight.w600, fontSize: 15),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(listClock(c.at), style: TextStyle(color: unread ? p.primary : p.textMuted, fontSize: 11.5, fontWeight: unread ? FontWeight.w700 : FontWeight.w400)),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (mineLast && !widget.typing) Padding(padding: const EdgeInsets.only(right: 4), child: StatusTicks(status: c.lastStatus, color: p.textMuted, readColor: p.tertiary, size: 15)),
                            Expanded(
                              child: Text(
                                widget.typing ? 'typing...' : (c.preview.isEmpty ? (c.isGroup ? '${c.memberCount} members' : 'No messages yet') : '$prefix${c.preview}'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: widget.typing ? p.primary : (unread ? p.textStrong : p.textMuted), fontSize: 13, fontWeight: unread ? FontWeight.w600 : FontWeight.w400),
                              ),
                            ),
                            if (unread)
                              Container(
                                margin: const EdgeInsets.only(left: 6),
                                padding: EdgeInsets.symmetric(horizontal: c.unread > 0 ? 7 : 4.5, vertical: c.unread > 0 ? 2 : 4.5),
                                decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(10)),
                                child: c.unread > 0 ? Text('${c.unread}', style: TextStyle(color: p.onPrimary, fontSize: 11, fontWeight: FontWeight.w800)) : null,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Builder(
                    builder: (ctx) => AnimatedOpacity(
                      duration: const Duration(milliseconds: 100),
                      opacity: _hover ? 1 : 0,
                      child: IconButton(
                        tooltip: 'Options',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.more_vert, size: 18, color: p.textMuted),
                        onPressed: () {
                          final box = ctx.findRenderObject() as RenderBox;
                          widget.onMenu(box.localToGlobal(Offset(0, box.size.height)));
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
