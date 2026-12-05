import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:material_ui/material_ui.dart';

const _emojis = [
  '😀', '😁', '😂', '🤣', '😊', '😍', '😘', '😎', '🤔', '😅', '😉', '🙂', '🙃', '😴', '😢', '😭',
  '😡', '😮', '🤯', '🥳', '🤝', '👍', '👎', '👏', '🙌', '🙏', '💪', '👌', '✌️', '🤞', '👋', '🫡',
  '❤️', '🧡', '💛', '💚', '💙', '💜', '🔥', '✨', '🎉', '✅', '❌', '⚠️', '♻️', '🗑️', '🚛', '📍',
  '📞', '💬', '📷', '📎', '💰', '🕒', '📅', '🌍', '🌱', '🏠', '⭐', '💯', '🙈', '😇', '🤗', '👀',
];

/// The box at the bottom of a conversation: text with @mentions in groups, emoji, files, a place, and the reply or edit
/// banner above it. Enter sends and Shift+Enter starts a new line.
class MessageComposer extends StatefulWidget {
  const MessageComposer({
    super.key,
    required this.isGroup,
    required this.members,
    required this.sending,
    required this.onSubmit,
    required this.onPickFiles,
    required this.onLocation,
    required this.onTyping,
    required this.onCancelReply,
    required this.onCancelEdit,
    this.replyTo,
    this.editing,
    this.myId = '',
  });

  final bool isGroup;

  /// People who can be tagged with @: the members of a group, or the other person in a direct chat.
  final List<ChatPerson> members;
  final bool sending;
  final String myId;
  final ChatMessageModel? replyTo;
  final ChatMessageModel? editing;
  /// Returns true when the message went out, so the box can be cleared. A failure keeps the text for another try.
  final Future<bool> Function(String text, List<String> mentions, bool mentionAll) onSubmit;
  final void Function(FileType type) onPickFiles;
  final void Function(int liveMinutes) onLocation;
  final VoidCallback onTyping;
  final VoidCallback onCancelReply;
  final VoidCallback onCancelEdit;

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  final Map<String, ChatPerson> _picked = {}; // lower case name to person
  bool _emoji = false;
  List<ChatPerson> _suggest = const [];
  bool _suggestAll = false;
  int _atStart = -1;
  String _needle = '';

  @override
  void didUpdateWidget(covariant MessageComposer old) {
    super.didUpdateWidget(old);
    if (widget.editing != null && widget.editing?.id != old.editing?.id) {
      _text.text = widget.editing!.content;
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
      _focus.requestFocus();
    } else if (widget.editing == null && old.editing != null) {
      _text.clear();
    }
    if (widget.replyTo != null && widget.replyTo?.id != old.replyTo?.id) _focus.requestFocus();
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String value) {
    widget.onTyping();
    if (widget.members.isEmpty) return;
    final cursor = _text.selection.baseOffset;
    if (cursor < 0 || cursor > value.length) return _clearSuggest();
    final before = value.substring(0, cursor);
    final at = before.lastIndexOf('@');
    if (at < 0 || (at > 0 && !RegExp(r'\s').hasMatch(before[at - 1]))) return _clearSuggest();
    final query = before.substring(at + 1);
    if (query.contains('\n') || query.length > 30) return _clearSuggest();
    final needle = query.toLowerCase();
    // Search by name, full name, username or email. Best matches first.
    final scored = <MapEntry<ChatPerson, int>>[
      for (final m in widget.members)
        if (m.id != widget.myId) MapEntry(m, m.matchScore(needle)),
    ]..removeWhere((e) => e.value == 0);
    scored.sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.tagName.toLowerCase().compareTo(b.key.tagName.toLowerCase()));
    final found = scored.take(8).map((e) => e.key).toList();
    setState(() {
      _atStart = at;
      _suggest = found;
      _suggestAll = widget.isGroup && (needle.isEmpty || 'all'.contains(needle) || 'everyone'.contains(needle));
      _needle = needle;
    });
  }

  void _clearSuggest() {
    if (_suggest.isEmpty && !_suggestAll && _atStart < 0) return;
    setState(() {
      _suggest = const [];
      _suggestAll = false;
      _atStart = -1;
    });
  }

  void _insertMention(String name, {ChatPerson? person}) {
    final cursor = _text.selection.baseOffset;
    if (_atStart < 0 || cursor < _atStart) return;
    final value = _text.text;
    final next = '${value.substring(0, _atStart)}@$name ${value.substring(cursor)}';
    if (person != null) _picked[name.toLowerCase()] = person;
    _text.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: _atStart + name.length + 2));
    _clearSuggest();
    _focus.requestFocus();
  }

  void _insertEmoji(String e) {
    final sel = _text.selection;
    final value = _text.text;
    final start = sel.start < 0 ? value.length : sel.start;
    final end = sel.end < 0 ? value.length : sel.end;
    _text.value = TextEditingValue(
      text: value.replaceRange(start, end, e),
      selection: TextSelection.collapsed(offset: start + e.length),
    );
    _focus.requestFocus();
  }

  Future<void> _submit() async {
    final value = _text.text.trim();
    if (value.isEmpty || widget.sending) return;
    final lower = value.toLowerCase();
    final ids = <String>[
      for (final entry in _picked.entries)
        if (lower.contains('@${entry.key}')) entry.value.id
    ];
    // A name typed by hand, such as @jdoe, counts as a tag too, as long as that person is in the chat.
    if (widget.members.isNotEmpty) {
      for (final m in widget.members) {
        if (m.id == widget.myId || ids.contains(m.id)) continue;
        for (final alias in m.aliases) {
          final found = RegExp('@${RegExp.escape(alias)}(?![\\p{L}\\p{N}_])', caseSensitive: false, unicode: true).hasMatch(value);
          if (found) {
            ids.add(m.id);
            break;
          }
        }
      }
    }
    final all = widget.isGroup && RegExp(r'(^|\s)@(all|everyone)\b', caseSensitive: false).hasMatch(value);
    final ok = await widget.onSubmit(value, ids, all);
    if (!mounted || !ok) return;
    _text.clear();
    _picked.clear();
    _clearSuggest();
    if (_emoji) setState(() => _emoji = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reply = widget.replyTo;
    final editing = widget.editing;
    return Container(
      decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.outline))),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_suggest.isNotEmpty || _suggestAll) _suggestions(p),
            if (reply != null || editing != null) _banner(p, reply, editing),
            if (_emoji) _emojiPanel(p),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Emoji',
                    onPressed: () => setState(() => _emoji = !_emoji),
                    icon: Icon(_emoji ? Icons.keyboard_alt_outlined : Icons.emoji_emotions_outlined, color: p.textMuted),
                  ),
                  if (editing == null) _attach(p),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Focus(
                      onKeyEvent: (node, event) {
                        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter && !HardwareKeyboard.instance.isShiftPressed) {
                          _submit();
                          return KeyEventResult.handled;
                        }
                        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape && (reply != null || editing != null)) {
                          editing != null ? widget.onCancelEdit() : widget.onCancelReply();
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        onChanged: _changed,
                        minLines: 1,
                        maxLines: 6,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(color: p.textStrong),
                        decoration: InputDecoration(
                          hintText: editing != null ? 'Edit your message' : (widget.members.isNotEmpty ? 'Write a message, @ to tag someone' : 'Write a message'),
                          filled: true,
                          fillColor: p.surfaceAlt,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: editing != null ? 'Save' : 'Send',
                    style: IconButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
                    onPressed: widget.sending ? null : _submit,
                    icon: widget.sending
                        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                        : Icon(editing != null ? Icons.check : Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _attach(GarbigoPalette p) {
    return PopupMenuButton<String>(
      tooltip: 'Attach',
      icon: Icon(Icons.attach_file, color: p.textMuted),
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      onSelected: (v) {
        switch (v) {
          case 'media':
            widget.onPickFiles(FileType.media);
          case 'file':
            widget.onPickFiles(FileType.any);
          case 'pin':
            widget.onLocation(0);
          case 'live15':
            widget.onLocation(15);
          case 'live60':
            widget.onLocation(60);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'media', child: ListTile(dense: true, leading: Icon(Icons.photo_library_outlined), title: Text('Photos and videos'))),
        PopupMenuItem(value: 'file', child: ListTile(dense: true, leading: Icon(Icons.insert_drive_file_outlined), title: Text('Document or file'))),
        PopupMenuItem(value: 'pin', child: ListTile(dense: true, leading: Icon(Icons.place_outlined), title: Text('My location'))),
        PopupMenuItem(value: 'live15', child: ListTile(dense: true, leading: Icon(Icons.share_location), title: Text('Live location, 15 minutes'))),
        PopupMenuItem(value: 'live60', child: ListTile(dense: true, leading: Icon(Icons.share_location), title: Text('Live location, 1 hour'))),
      ],
    );
  }

  Widget _banner(GarbigoPalette p, ChatMessageModel? reply, ChatMessageModel? editing) {
    final isEdit = editing != null;
    final m = editing ?? reply!;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: p.primary, width: 3)),
      ),
      child: Row(
        children: [
          Icon(isEdit ? Icons.edit_outlined : Icons.reply, size: 18, color: p.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEdit ? 'Editing message' : 'Replying to ${m.senderId == widget.myId ? 'yourself' : (m.senderName.isEmpty ? 'message' : m.senderName)}',
                  style: TextStyle(color: p.primary, fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
                Text(m.preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cancel',
            visualDensity: VisualDensity.compact,
            onPressed: isEdit ? widget.onCancelEdit : widget.onCancelReply,
            icon: Icon(Icons.close, size: 18, color: p.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _suggestions(GarbigoPalette p) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 260),
      decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.outline))),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 4),
        children: [
          if (_suggestAll)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 16, backgroundColor: p.primarySoft, child: Icon(Icons.groups_2_outlined, size: 18, color: p.primary)),
              title: const Text('@all'),
              subtitle: const Text('Notify everyone in the group'),
              onTap: () => _insertMention('all'),
            ),
          for (final person in _suggest)
            ListTile(
              dense: true,
              leading: ChatAvatar(name: person.tagName, photo: person.photo, radius: 16),
              title: Text(person.tagName, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600)),
              subtitle: person.hint(_needle).isEmpty ? null : Text(person.hint(_needle), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted, fontSize: 12)),
              onTap: () => _insertMention(person.tagName, person: person),
            ),
        ],
      ),
    );
  }

  Widget _emojiPanel(GarbigoPalette p) {
    return Container(
      height: 168,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.outline))),
      child: GridView.count(
        crossAxisCount: 8,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        children: [
          for (final e in _emojis)
            InkResponse(onTap: () => _insertEmoji(e), radius: 20, child: Center(child: Text(e, style: const TextStyle(fontSize: 22)))),
        ],
      ),
    );
  }
}
