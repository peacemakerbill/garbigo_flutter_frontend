import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/features/calls/call_controller.dart';
import 'package:garbigo_frontend/features/calls/call_models.dart' show CallMedia;
import 'package:garbigo_frontend/features/messenger/attachment_widgets.dart';
import 'package:garbigo_frontend/features/messenger/location_bubble.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:material_ui/material_ui.dart';

const quickReactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// One message in a conversation: who sent it, what it quotes, the text, photo, file or place, the reactions and the
/// ticks. A button at the side (or a long press) opens reply, react, copy, edit and delete.
class MessageBubble extends StatefulWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.myId,
    required this.showSender,
    required this.gallery,
    required this.names,
    this.people = const {},
    required this.onOpenPerson,
    required this.onReply,
    required this.onReact,
    required this.onEdit,
    required this.onDeleteForMe,
    required this.onDeleteForEveryone,
    this.onJumpTo,
  });

  final ChatMessageModel message;
  final bool mine;
  final String myId;

  /// True in a group, for messages from other people: their picture and name show above the text.
  final bool showSender;

  /// Every photo in the conversation, for the viewer.
  final List<ChatMessageModel> gallery;

  /// Person id to name, used for @mentions and the reaction tooltips.
  final Map<String, String> names;

  /// Person id to the person, when known: tags then show the picture and the full name.
  final Map<String, ChatPerson> people;
  final void Function(String userId) onOpenPerson;
  final VoidCallback onReply;
  final void Function(String emoji) onReact;
  final VoidCallback onEdit;
  final VoidCallback onDeleteForMe;
  final VoidCallback onDeleteForEveryone;
  final void Function(String messageId)? onJumpTo;

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> {
  bool _hover = false;

  ChatMessageModel get m => widget.message;

  Future<void> _menu(Offset at) async {
    final p = context.palette;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      position: RelativeRect.fromRect(Rect.fromLTWH(at.dx, at.dy, 1, 1), Offset.zero & overlay.size),
      items: [
        if (!m.deleted)
          PopupMenuItem<String>(
            enabled: false,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final e in quickReactions)
                  InkResponse(
                    onTap: () => Navigator.of(context).pop('react:$e'),
                    radius: 22,
                    child: Padding(padding: const EdgeInsets.all(6), child: Text(e, style: const TextStyle(fontSize: 22))),
                  ),
              ],
            ),
          ),
        if (!m.deleted) const PopupMenuItem<String>(value: 'reply', child: ListTile(dense: true, leading: Icon(Icons.reply), title: Text('Reply'))),
        if (!m.deleted && m.content.isNotEmpty && m.type != 'LOCATION')
          const PopupMenuItem<String>(value: 'copy', child: ListTile(dense: true, leading: Icon(Icons.copy_outlined), title: Text('Copy'))),
        if (widget.mine && m.canEditNow)
          const PopupMenuItem<String>(value: 'edit', child: ListTile(dense: true, leading: Icon(Icons.edit_outlined), title: Text('Edit'))),
        const PopupMenuItem<String>(value: 'me', child: ListTile(dense: true, leading: Icon(Icons.delete_outline), title: Text('Delete for me'))),
        if (widget.mine && !m.deleted)
          PopupMenuItem<String>(
            value: 'all',
            child: ListTile(dense: true, leading: Icon(Icons.delete_forever_outlined, color: p.danger), title: Text('Delete for everyone', style: TextStyle(color: p.danger))),
          ),
      ],
    );
    if (choice == null || !mounted) return;
    if (choice.startsWith('react:')) return widget.onReact(choice.substring(6));
    switch (choice) {
      case 'reply':
        widget.onReply();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.content));
        Toaster.info('Copied.');
      case 'edit':
        widget.onEdit();
      case 'me':
        widget.onDeleteForMe();
      case 'all':
        widget.onDeleteForEveryone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (m.isCall) return _callLine(p);
    final mine = widget.mine;
    final ink = mine ? p.onPrimary : p.textStrong;
    final soft = (mine ? p.onPrimary : p.textMuted).withValues(alpha: 0.78);
    final maxWidth = MediaQuery.of(context).size.width * 0.72;

    final bubble = Container(
      constraints: BoxConstraints(maxWidth: maxWidth.clamp(220.0, 520.0)),
      padding: const EdgeInsets.fromLTRB(11, 8, 11, 6),
      decoration: BoxDecoration(
        color: mine ? p.primary : p.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(p.radius),
          topRight: Radius.circular(p.radius),
          bottomLeft: Radius.circular(mine ? p.radius : 4),
          bottomRight: Radius.circular(mine ? 4 : p.radius),
        ),
        border: mine ? null : Border.all(color: p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showSender && !mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: GestureDetector(
                onTap: () => widget.onOpenPerson(m.senderId),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Text(m.senderName.isEmpty ? 'Member' : m.senderName, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.primary)),
                ),
              ),
            ),
          if (m.replyTo != null && !m.deleted) _quote(p, m.replyTo!),
          _body(p, ink, soft),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (m.editedAt != null && !m.deleted) Padding(padding: const EdgeInsets.only(right: 5), child: Text('edited', style: TextStyle(fontSize: 10.5, color: soft))),
              Text(hm(m.createdAt), style: TextStyle(fontSize: 10.5, color: soft)),
              if (mine && !m.deleted) ...[const SizedBox(width: 4), StatusTicks(status: _tickStatus(), color: soft, readColor: p.tertiary, size: 14)],
            ],
          ),
        ],
      ),
    );

    final actions = AnimatedOpacity(
      duration: const Duration(milliseconds: 120),
      opacity: _hover ? 1 : 0,
      child: IgnorePointer(
        ignoring: !_hover,
        child: Builder(
          builder: (ctx) => IconButton(
            tooltip: 'Message options',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.expand_more, color: p.textMuted),
            onPressed: () {
              final box = ctx.findRenderObject() as RenderBox;
              _menu(box.localToGlobal(Offset(0, box.size.height)));
            },
          ),
        ),
      ),
    );

    final reactions = _reactions(p);

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onLongPressStart: (d) => _menu(d.globalPosition),
        onSecondaryTapDown: (d) => _menu(d.globalPosition),
        child: Padding(
          padding: EdgeInsets.only(top: 2, bottom: reactions == null ? 2 : 10),
          child: Row(
            mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (widget.showSender && !mine)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () => widget.onOpenPerson(m.senderId),
                    child: MouseRegion(cursor: SystemMouseCursors.click, child: ChatAvatar(name: m.senderName, photo: m.senderPhoto, radius: 14)),
                  ),
                ),
              if (mine) actions,
              Flexible(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    bubble,
                    if (reactions != null) Positioned(left: mine ? null : 8, right: mine ? 8 : null, bottom: -14, child: reactions),
                  ],
                ),
              ),
              if (!mine) actions,
            ],
          ),
        ),
      ),
    );
  }

  /// Read when someone else has read it, even if the server's status word lags behind.
  String _tickStatus() {
    if (m.readBy.any((id) => id != widget.myId)) return 'READ';
    return m.status;
  }

  Widget _quote(GarbigoPalette p, ReplyRef r) {
    final mine = widget.mine;
    final isMe = r.senderId == widget.myId;
    return GestureDetector(
      onTap: widget.onJumpTo == null ? null : () => widget.onJumpTo!(r.messageId),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
        decoration: BoxDecoration(
          color: (mine ? p.onPrimary : p.primary).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: mine ? p.onPrimary : p.primary, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(isMe ? 'You' : (r.senderName.isEmpty ? 'Message' : r.senderName), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: mine ? p.onPrimary : p.primary)),
            Text(
              switch (r.type) {
                'IMAGE' => r.content.isEmpty ? 'Photo' : 'Photo: ${r.content}',
                'VIDEO' => 'Video',
                'VOICE' => 'Voice note',
                'DOCUMENT' => r.content.isEmpty ? 'Document' : r.content,
                'LOCATION' => 'Location',
                _ => r.content,
              },
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: (mine ? p.onPrimary : p.textMuted).withValues(alpha: 0.9)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(GarbigoPalette p, Color ink, Color soft) {
    if (m.deleted) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.block, size: 15, color: soft),
          const SizedBox(width: 6),
          Text('This message was deleted', style: TextStyle(fontStyle: FontStyle.italic, color: soft)),
        ],
      );
    }
    if (m.isLocation) return LocationBubble(location: m.location!, mine: widget.mine);
    if (m.isFile) {
      final caption = m.content.trim();
      final showCaption = caption.isNotEmpty && caption != (m.fileName ?? '');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          MessageFileView(message: m, mine: widget.mine, gallery: widget.gallery),
          if (showCaption) Padding(padding: const EdgeInsets.only(top: 6), child: _text(p, ink, caption)),
        ],
      );
    }
    return _text(p, ink, m.content);
  }

  /// The text, with each person who was tagged shown as a small chip: their picture and full name. Tapping a chip opens
  /// that person. A tag of you stands out.
  Widget _text(GarbigoPalette p, Color ink, String text) {
    final style = TextStyle(color: ink, height: 1.38, fontSize: 14.5);
    final tagged = <String, String>{}; // lower case spelling to id, empty id for @all
    for (final id in m.mentionedUserIds) {
      final person = widget.people[id];
      for (final alias in person?.aliases ?? const <String>[]) {
        tagged[alias.toLowerCase()] = id;
      }
      final name = widget.names[id];
      if (name != null && name.isNotEmpty) tagged[name.toLowerCase()] = id;
    }
    if (m.mentionAll) {
      tagged['all'] = '';
      tagged['everyone'] = '';
    }
    if (tagged.isEmpty || !text.contains('@')) return Text(text, style: style);
    final keys = tagged.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    final pattern = RegExp('@(${keys.map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}_])', caseSensitive: false, unicode: true);
    final spans = <InlineSpan>[];
    var from = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > from) spans.add(TextSpan(text: text.substring(from, match.start)));
      final id = tagged[match.group(1)!.toLowerCase()] ?? '';
      final person = id.isEmpty ? null : widget.people[id];
      final label = id.isEmpty ? '@${match.group(1)!.toLowerCase()}' : '@${person?.tagName ?? widget.names[id] ?? match.group(1)!}';
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _TagChip(
            label: label,
            person: person,
            everyone: id.isEmpty,
            onMine: widget.mine,
            you: id.isNotEmpty && id == widget.myId,
            style: style,
            onTap: id.isEmpty ? null : () => widget.onOpenPerson(id),
          ),
        ),
      );
      from = match.end;
    }
    if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
    return Text.rich(TextSpan(style: style, children: spans));
  }

  Widget? _reactions(GarbigoPalette p) {
    if (m.reactions.isEmpty || m.deleted) return null;
    return Wrap(
      spacing: 4,
      children: [
        for (final entry in m.reactions.entries)
          Tooltip(
            message: entry.value.map((id) => id == widget.myId ? 'You' : (widget.names[id] ?? 'Someone')).join(', '),
            child: GestureDetector(
              onTap: () => widget.onReact(entry.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: entry.value.contains(widget.myId) ? p.primarySoft : p.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: entry.value.contains(widget.myId) ? p.primary : p.outline),
                ),
                child: Text(entry.value.length > 1 ? '${entry.key} ${entry.value.length}' : entry.key, style: TextStyle(fontSize: 12, color: p.textStrong)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _callLine(GarbigoPalette p) {
    final call = m.call;
    final video = call?.video ?? false;
    final missed = const {'MISSED', 'DECLINED', 'CANCELLED', 'NO_ANSWER'}.contains((call?.status ?? '').toUpperCase());
    final open = call?.isOpen ?? false;
    final secs = call?.seconds ?? 0;
    final length = secs <= 0 ? '' : (secs >= 60 ? ' · ${secs ~/ 60} min ${secs % 60} s' : ' · $secs s');
    return Consumer(
      builder: (context, ref, _) {
        final ctl = ref.read(callProvider.notifier);
        final callId = call?.callId ?? '';
        // An open call can be joined from its line. A finished one can be rung again.
        final VoidCallback? onTap = open && callId.isNotEmpty
            ? () => ctl.joinCall(callId)
            : (m.chatId.isNotEmpty ? () => ctl.startCall(m.chatId, video ? CallMedia.video : CallMedia.audio) : null);
        final hint = open ? 'Tap to join' : 'Tap to call back';
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Material(
              color: p.surfaceAlt,
              shape: StadiumBorder(side: BorderSide(color: open ? p.success : p.outline)),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        open
                            ? (video ? Icons.videocam : Icons.call)
                            : (missed ? (video ? Icons.videocam_off_outlined : Icons.phone_missed) : (video ? Icons.videocam_outlined : Icons.call_outlined)),
                        size: 16,
                        color: open ? p.success : (missed ? p.danger : p.textMuted),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          open
                              ? '${video ? 'Video' : 'Voice'} call in progress  ·  $hint'
                              : '${missed ? 'Missed ' : ''}${video ? 'video' : 'voice'} call$length  ·  ${hm(m.createdAt)}${onTap == null ? '' : '  ·  $hint'}',
                          style: TextStyle(color: p.textMuted, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A tagged person inside a message: a small round picture and the full name, tappable.
class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.person,
    required this.everyone,
    required this.onMine,
    required this.you,
    required this.style,
    required this.onTap,
  });

  final String label;
  final ChatPerson? person;
  final bool everyone;
  final bool onMine;
  final bool you;
  final TextStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final Color back = you ? tint(p.warning, 0.32) : (onMine ? Colors.white.withValues(alpha: 0.22) : p.primarySoft);
    final Color ink = you ? p.textStrong : (onMine ? p.onPrimary : p.primary);
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 1),
          padding: const EdgeInsets.fromLTRB(3, 2, 8, 2),
          decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(999)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (everyone)
                CircleAvatar(radius: 9, backgroundColor: p.primary, child: Icon(Icons.groups_2_outlined, size: 11, color: p.onPrimary))
              else
                ChatAvatar(name: person?.tagName ?? label.replaceFirst('@', ''), photo: person?.photo, radius: 9),
              const SizedBox(width: 5),
              Flexible(child: Text(label, style: style.copyWith(color: ink, fontWeight: FontWeight.w800, fontSize: 13.5, height: 1.2))),
            ],
          ),
        ),
      ),
    );
  }
}
