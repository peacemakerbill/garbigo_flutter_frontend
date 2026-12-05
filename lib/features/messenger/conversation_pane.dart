import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/files/pick_files.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';
import 'package:garbigo_frontend/core/widgets/user_chip.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/calls/call_controller.dart';
import 'package:garbigo_frontend/features/calls/call_models.dart' show CallMedia;
import 'package:garbigo_frontend/features/calls/calls_page.dart' show ActiveCallBanner;
import 'package:garbigo_frontend/features/maps/device_location.dart';
import 'package:garbigo_frontend/features/maps/garbigo_map.dart' show DevicePosition;
import 'package:garbigo_frontend/features/maps/maps_api.dart';
import 'package:garbigo_frontend/features/messenger/message_bubble.dart';
import 'package:garbigo_frontend/features/messenger/message_composer.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_common.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/messenger_realtime.dart';
import 'package:garbigo_frontend/features/messenger/messenger_state.dart';
import 'package:garbigo_frontend/features/messenger/send_preview_dialog.dart';
import 'package:material_ui/material_ui.dart';

int _rank(String s) => switch (s) {
      'SENDING' => 0,
      'SENT' => 1,
      'DELIVERED' => 2,
      'READ' => 3,
      _ => 1,
    };

/// One open conversation inside the messenger: the header, the messages and the box to write in. It lives next to the
/// chat list, so nothing is covered. Tapping the title opens the person's card or the group's details.
class ConversationPane extends ConsumerStatefulWidget {
  const ConversationPane({super.key, required this.chat, required this.onBack, required this.showBack});

  final OpenChat chat;
  final VoidCallback onBack;
  final bool showBack;

  @override
  ConsumerState<ConversationPane> createState() => _ConversationPaneState();
}

class _ConversationPaneState extends ConsumerState<ConversationPane> {
  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _keys = {};
  List<ChatMessageModel> _messages = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 0;
  String? _error;
  bool _sending = false;
  String? _uploadLabel;
  double? _uploadFraction;
  ChatMessageModel? _replyTo;
  ChatMessageModel? _editing;
  GroupDetails? _group;
  Timer? _slow;
  StreamSubscription<ChatEvent>? _events;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);

  // The live location this phone is sharing from this conversation, if any.
  String? _liveMessageId;
  DateTime? _liveUntil;
  StreamSubscription<DevicePosition>? _liveSub;
  DateTime _lastLiveSent = DateTime.fromMillisecondsSinceEpoch(0);

  static const _pageSize = 50;

  String get _me => ref.read(userProvider).user?.id ?? '';
  String get _chatId => widget.chat.id;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.chat.groupId != null) _loadGroup();
    _events = ref.read(messengerRealtimeProvider).events.listen(_onEvent);
    _slow = Timer.periodic(const Duration(seconds: 25), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _events?.cancel();
    _slow?.cancel();
    _liveSub?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- loading

  Future<void> _loadGroup() async {
    try {
      final g = await ref.read(messengerApiProvider).group(widget.chat.groupId!);
      if (mounted) setState(() => _group = g);
    } catch (_) {
      // Without the member list, tagging is simply unavailable.
    }
  }

  Future<void> _load({bool quiet = false}) async {
    try {
      final fresh = await ref.read(messengerApiProvider).messages(_chatId, size: _pageSize);
      if (!mounted) return;
      setState(() {
        _messages = _merge(fresh);
        if (!quiet || _page == 0) _hasMore = fresh.length >= _pageSize;
        _error = null;
        _loading = false;
      });
      _markRead();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!quiet || _messages.isEmpty) _error = describeServiceError(e);
      });
    }
  }

  /// The newest page from the server replaces what is shown for that stretch of time. Older pages already loaded stay.
  List<ChatMessageModel> _merge(List<ChatMessageModel> fresh) {
    if (fresh.isEmpty) return _messages.where((m) => m.status == 'SENDING').toList();
    final oldest = fresh.first.createdAt;
    final keep = _messages.where((m) => m.createdAt.isBefore(oldest)).toList();
    return [...keep, ...fresh];
  }

  Future<void> _loadEarlier() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final next = _page + 1;
      final older = await ref.read(messengerApiProvider).messages(_chatId, page: next, size: _pageSize);
      if (!mounted) return;
      setState(() {
        _page = next;
        _hasMore = older.length >= _pageSize;
        final known = _messages.map((m) => m.id).toSet();
        _messages = [...older.where((m) => !known.contains(m.id)), ..._messages];
      });
    } catch (e) {
      Toaster.error(describeServiceError(e));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _markRead() => ref.read(chatsProvider.notifier).markRead(_chatId);

  // --------------------------------------------------------------- realtime

  void _upsert(ChatMessageModel m) {
    final index = _messages.indexWhere((e) => e.id == m.id);
    if (index >= 0) {
      _messages = [for (var i = 0; i < _messages.length; i++) i == index ? m : _messages[i]];
    } else {
      _messages = [..._messages, m]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
  }

  void _onEvent(ChatEvent e) {
    if (!mounted) return;
    if (e is MessageArrived && e.message.chatId == _chatId) {
      final isNew = !_messages.any((m) => m.id == e.message.id);
      setState(() => _upsert(e.message));
      if (isNew && e.message.senderId != _me) {
        _markRead();
        _toBottomIfNear();
      }
    } else if (e is LocationMoved && e.chatId == _chatId) {
      setState(() => _messages = [for (final m in _messages) m.id == e.messageId ? m.copyWith(location: e.location) : m]);
    } else if (e is DeliveryChanged && e.chatId == _chatId) {
      setState(() => _messages = [for (final m in _messages) m.id == e.messageId && _rank(e.status) > _rank(m.status) ? m.copyWith(status: e.status) : m]);
    } else if (e is ReadReceipt && e.chatId == _chatId) {
      setState(() {
        _messages = [
          for (final m in _messages)
            m.id == e.messageId ? m.copyWith(status: 'READ', readBy: m.readBy.contains(e.readBy) ? m.readBy : [...m.readBy, e.readBy]) : m
        ];
      });
    } else if (e is ReactionsChanged && e.chatId == _chatId) {
      setState(() => _messages = [for (final m in _messages) m.id == e.messageId ? m.copyWith(reactions: e.reactions) : m]);
    } else if (e is GroupsChanged && widget.chat.groupId != null) {
      _loadGroup();
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    });
  }

  void _toBottomIfNear() {
    if (_scroll.hasClients && _scroll.offset < 240) _toBottom();
  }

  void _typed() {
    final now = DateTime.now();
    if (now.difference(_lastTypingSent) > const Duration(seconds: 3)) {
      _lastTypingSent = now;
      ref.read(messengerRealtimeProvider).typing(_chatId);
    }
  }

  // ---------------------------------------------------------------- actions

  Future<bool> _submit(String text, List<String> mentions, bool all) async {
    final api = ref.read(messengerApiProvider);
    setState(() => _sending = true);
    try {
      final editing = _editing;
      if (editing != null) {
        final saved = await api.edit(editing.id, text, mentions: mentions, mentionAll: all);
        if (!mounted) return true;
        setState(() {
          _upsert(saved);
          _editing = null;
        });
      } else {
        final sent = await api.sendText(_chatId, text, replyTo: _replyTo?.id, mentions: mentions, mentionAll: all);
        if (!mounted) return true;
        setState(() {
          _upsert(sent);
          _replyTo = null;
        });
        _toBottom();
      }
      return true;
    } catch (e) {
      Toaster.error(describeServiceError(e));
      return false;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickFiles(FileType type) async {
    FilePickerResult? picked;
    try {
      picked = await pickFilesAnywhere(type: type, allowMultiple: true, withData: true);
    } catch (e) {
      Toaster.error('Could not open the file picker.');
      return;
    }
    if (picked == null || picked.files.isEmpty || !mounted) return;
    final usable = picked.files.where((f) => f.bytes != null).toList();
    if (usable.isEmpty) {
      Toaster.error('That file could not be read.');
      return;
    }
    final recipient = widget.chat.title;
    final choice = await showSendPreview(context, usable, recipient: recipient);
    if (choice == null || !mounted) return;
    await _sendFiles(choice);
  }

  Future<void> _sendFiles(SendChoice choice) async {
    final api = ref.read(messengerApiProvider);
    final reply = _replyTo?.id;
    var done = 0;
    for (final f in choice.files) {
      if (!mounted) return;
      setState(() {
        _uploadLabel = choice.files.length > 1 ? 'Sending ${done + 1} of ${choice.files.length}: ${f.name}' : 'Sending ${f.name}';
        _uploadFraction = 0;
      });
      try {
        final sent = await api.sendFile(
          _chatId,
          f.bytes!,
          f.name,
          caption: done == 0 ? choice.caption : '',
          replyTo: done == 0 ? reply : null,
          onProgress: (count, total) {
            if (mounted && total > 0) setState(() => _uploadFraction = count / total);
          },
        );
        done++;
        if (!mounted) return;
        setState(() {
          _upsert(sent);
          if (done == 1) _replyTo = null;
        });
        _toBottom();
      } catch (e) {
        Toaster.error('${f.name}: ${describeServiceError(e)}');
      }
    }
    if (mounted) {
      setState(() {
        _uploadLabel = null;
        _uploadFraction = null;
      });
    }
  }

  Future<void> _react(ChatMessageModel m, String emoji) async {
    final api = ref.read(messengerApiProvider);
    final me = _me;
    final had = m.reactions[emoji]?.contains(me) ?? false;
    // Show it at once, then take the server's version.
    final optimistic = <String, List<String>>{};
    m.reactions.forEach((k, v) {
      final rest = v.where((id) => id != me).toList();
      if (rest.isNotEmpty) optimistic[k] = rest;
    });
    if (!had) optimistic[emoji] = [...(optimistic[emoji] ?? const <String>[]), me];
    setState(() => _messages = [for (final x in _messages) x.id == m.id ? x.copyWith(reactions: optimistic) : x]);
    try {
      final real = had ? await api.removeReaction(m.id) : await api.react(m.id, emoji);
      if (mounted) setState(() => _messages = [for (final x in _messages) x.id == m.id ? x.copyWith(reactions: real) : x]);
    } catch (e) {
      Toaster.error(describeServiceError(e));
      if (mounted) setState(() => _messages = [for (final x in _messages) x.id == m.id ? m : x]);
    }
  }

  Future<void> _deleteForMe(ChatMessageModel m) async {
    if (!await _confirm('Delete for you?', 'This removes the message from your view only. Other people still see it.', 'Delete')) return;
    try {
      await ref.read(messengerApiProvider).deleteForMe(m.id);
      if (mounted) setState(() => _messages = _messages.where((x) => x.id != m.id).toList());
    } catch (e) {
      Toaster.error(describeServiceError(e));
    }
  }

  Future<void> _deleteForEveryone(ChatMessageModel m) async {
    if (!await _confirm('Delete for everyone?', 'The message is replaced with "This message was deleted" for everyone in this chat.', 'Delete for everyone')) return;
    try {
      await ref.read(messengerApiProvider).deleteForEveryone(m.id);
      if (mounted) setState(() => _upsert(m.copyWith(deleted: true, content: 'This message was deleted')));
    } catch (e) {
      Toaster.error(describeServiceError(e));
    }
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white), onPressed: () => Navigator.of(ctx).pop(true), child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  void _jumpTo(String messageId) {
    final ctx = _keys[messageId]?.currentContext;
    if (ctx == null) {
      Toaster.info('Scroll up to find the original message.');
      return;
    }
    Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.4);
  }

  void _openPerson(String id) {
    if (id.isEmpty) return;
    showPersonPreview(context, id);
  }

  void _openInfo() {
    if (widget.chat.groupId != null) {
      ref.read(chatInfoOpenProvider.notifier).state = true;
    } else if ((widget.chat.otherUserId ?? '').isNotEmpty) {
      showPersonPreview(context, widget.chat.otherUserId!);
    }
  }

  // --------------------------------------------------------- live locations

  Future<void> _shareLocation(int liveMinutes) async {
    try {
      final here = await currentPosition();
      String? label;
      String? address;
      try {
        final place = await ref.read(mapsApiProvider).reverse(here.point);
        label = place?.name;
        address = place?.address;
      } catch (_) {
        // The address is a nicety. The pin is sent without it.
      }
      final sent = await ref.read(messengerApiProvider).sendLocation(
            _chatId,
            here.point,
            label: liveMinutes > 0 ? 'Live location' : (label == null || label.isEmpty ? 'My location' : label),
            address: address,
            accuracy: here.accuracy,
            liveMinutes: liveMinutes,
          );
      if (!mounted) return;
      setState(() => _upsert(sent));
      _toBottom();
      if (liveMinutes > 0) _beginLive(sent.id, liveMinutes);
    } catch (e) {
      Toaster.error(e is LocationUnavailable ? e.message : describeServiceError(e));
    }
  }

  void _beginLive(String messageId, int minutes) {
    _liveSub?.cancel();
    setState(() {
      _liveMessageId = messageId;
      _liveUntil = DateTime.now().add(Duration(minutes: minutes));
    });
    _liveSub = positionStream().listen((pos) async {
      final until = _liveUntil;
      if (until == null || DateTime.now().isAfter(until)) return _endLive(notify: false);
      if (DateTime.now().difference(_lastLiveSent) < const Duration(seconds: 8)) return;
      _lastLiveSent = DateTime.now();
      try {
        await ref.read(messengerApiProvider).moveLive(messageId, pos.point, accuracy: pos.accuracy);
      } catch (_) {
        _endLive(notify: false);
      }
    });
  }

  Future<void> _endLive({bool notify = true}) async {
    final id = _liveMessageId;
    _liveSub?.cancel();
    _liveSub = null;
    if (mounted) {
      setState(() {
        _liveMessageId = null;
        _liveUntil = null;
      });
    }
    if (id != null && notify) {
      try {
        await ref.read(messengerApiProvider).stopLive(id);
      } catch (_) {}
      _load(quiet: true);
    }
  }

  // ------------------------------------------------------------------ build

  /// Everyone in the group by id, so a tag in a message can show the person's picture and full name.
  Map<String, ChatPerson> _people() {
    final out = {for (final m in _group?.members ?? const <GroupMember>[]) m.person.id: m.person};
    final other = _otherPerson();
    if (other != null) out.putIfAbsent(other.id, () => other);
    return out;
  }

  /// The person on the other side of a direct chat, so they can be tagged with @ like a group member.
  ChatPerson? _otherPerson() {
    if (widget.chat.groupId != null) return null;
    final id = widget.chat.otherUserId;
    if (id == null || id.isEmpty) return null;
    final summary = ref.read(chatsProvider).chats?.where((c) => c.id == _chatId).firstOrNull;
    return ChatPerson(
      id: id,
      name: summary?.title ?? widget.chat.title,
      photo: summary?.photo ?? widget.chat.photo,
      fullName: summary?.title ?? widget.chat.title,
    );
  }

  Map<String, String> _names() {
    final out = <String, String>{};
    for (final m in _group?.members ?? const <GroupMember>[]) {
      out[m.person.id] = m.person.tagName;
    }
    final other = widget.chat.otherUserId;
    if (other != null) out[other] = widget.chat.title;
    for (final m in _messages) {
      if (m.senderName.isNotEmpty) out.putIfAbsent(m.senderId, () => m.senderName);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final summary = ref.watch(chatsProvider.select((s) => s.chats?.where((c) => c.id == _chatId).firstOrNull));
    final typingBy = ref.watch(chatsProvider.select((s) => s.typing[_chatId]));
    final title = summary?.title ?? widget.chat.title;
    final photo = summary?.photo ?? widget.chat.photo;
    final isGroup = widget.chat.groupId != null;
    final names = _names();
    final other = _otherPerson();
    final members = isGroup
        ? [for (final m in _group?.members ?? const <GroupMember>[]) m.person]
        : (other == null ? const <ChatPerson>[] : [other]);

    String subtitle;
    if (typingBy != null && typingBy != _me) {
      subtitle = isGroup ? '${names[typingBy] ?? 'Someone'} is typing...' : 'typing...';
    } else if (isGroup) {
      subtitle = _group == null ? 'Tap for group info' : _group!.members.map((m) => m.person.id == _me ? 'You' : m.person.name).join(', ');
    } else {
      subtitle = presenceLine(summary?.online ?? false, summary?.lastSeen);
    }

    return Column(
      children: [
        Material(
          color: p.surface,
          child: InkWell(
            onTap: _openInfo,
            child: Container(
              padding: EdgeInsets.fromLTRB(widget.showBack ? 4 : 16, 10, 8, 10),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.outline))),
              child: Row(
                children: [
                  if (widget.showBack) IconButton(tooltip: 'Back to chats', onPressed: widget.onBack, icon: Icon(Icons.arrow_back, color: p.textStrong)),
                  ChatAvatar(name: title, photo: photo, online: !isGroup && (summary?.online ?? false), radius: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textStrong, fontSize: 16, fontWeight: FontWeight.w800)),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: typingBy != null ? p.primary : p.textMuted),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isGroup ? 'Start a group voice call' : 'Voice call',
                    onPressed: () => ref.read(callProvider.notifier).startCall(widget.chat.id, CallMedia.audio),
                    icon: Icon(Icons.call_outlined, color: p.textMuted),
                  ),
                  IconButton(
                    tooltip: isGroup ? 'Start a group video call' : 'Video call',
                    onPressed: () => ref.read(callProvider.notifier).startCall(widget.chat.id, CallMedia.video),
                    icon: Icon(Icons.videocam_outlined, color: p.textMuted),
                  ),
                  IconButton(
                    tooltip: isGroup ? 'Group info' : 'View profile',
                    onPressed: _openInfo,
                    icon: Icon(isGroup ? Icons.info_outline : Icons.person_outline, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_liveMessageId != null)
          Material(
            color: p.primarySoft,
            child: ListTile(
              dense: true,
              leading: Icon(Icons.share_location, color: p.primary),
              title: Text('You are sharing your live location', style: TextStyle(color: p.textStrong)),
              trailing: TextButton(onPressed: _endLive, child: const Text('Stop')),
            ),
          ),
        ActiveCallBanner(chatId: widget.chat.id),
        Expanded(child: Container(color: p.background, child: _body(p, names))),
        if (_uploadLabel != null)
          Container(
            color: p.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_uploadLabel!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                const SizedBox(height: 4),
                LinearProgressIndicator(value: (_uploadFraction ?? 0) >= 1 ? null : _uploadFraction, minHeight: 3),
              ],
            ),
          ),
        MessageComposer(
          isGroup: isGroup,
          members: members,
          myId: _me,
          sending: _sending,
          replyTo: _replyTo,
          editing: _editing,
          onSubmit: _submit,
          onPickFiles: _pickFiles,
          onLocation: _shareLocation,
          onTyping: _typed,
          onCancelReply: () => setState(() => _replyTo = null),
          onCancelEdit: () => setState(() => _editing = null),
        ),
      ],
    );
  }

  Widget _body(GarbigoPalette p, Map<String, String> names) {
    if (_loading) return Center(child: CircularProgressIndicator(color: p.primary));
    if (_error != null && _messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.danger)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => _load(), child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Say hello. Messages, files and shared places show up here.', textAlign: TextAlign.center, style: TextStyle(color: p.textMuted)),
        ),
      );
    }
    final me = _me;
    final reversed = _messages.reversed.toList();
    final gallery = _messages.where((m) => !m.deleted && (m.type == 'IMAGE' || (m.mimeType ?? '').startsWith('image/')) && (m.mediaUrl ?? '').isNotEmpty).toList();
    final isGroup = widget.chat.groupId != null;
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      itemCount: reversed.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= reversed.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: _loadingMore
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton.icon(onPressed: _loadEarlier, icon: const Icon(Icons.history, size: 18), label: const Text('Earlier messages')),
            ),
          );
        }
        final m = reversed[i];
        final older = i + 1 < reversed.length ? reversed[i + 1] : null;
        final heading = older == null || !sameDay(m.createdAt, older.createdAt);
        final mine = m.senderId == me;
        return Column(
          key: _keys.putIfAbsent(m.id, () => GlobalKey()),
          children: [
            if (heading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.outline)),
                  child: Text(dayHeading(m.createdAt), style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
            MessageBubble(
              message: m,
              mine: mine,
              myId: me,
              showSender: isGroup && !mine,
              gallery: gallery,
              names: names,
              people: _people(),
              onOpenPerson: _openPerson,
              onJumpTo: _jumpTo,
              onReply: () => setState(() {
                _editing = null;
                _replyTo = m;
              }),
              onReact: (emoji) => _react(m, emoji),
              onEdit: () => setState(() {
                _replyTo = null;
                _editing = m;
              }),
              onDeleteForMe: () => _deleteForMe(m),
              onDeleteForEveryone: () => _deleteForEveryone(m),
            ),
          ],
        );
      },
    );
  }
}
