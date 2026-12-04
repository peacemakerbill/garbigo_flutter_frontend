import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/maps/device_location.dart';
import 'package:garbigo_frontend/features/maps/garbigo_map.dart' show DevicePosition;
import 'package:garbigo_frontend/features/maps/maps_api.dart';
import 'package:garbigo_frontend/features/messenger/chat_list_page.dart';
import 'package:garbigo_frontend/features/messenger/group_info_page.dart';
import 'package:garbigo_frontend/features/messenger/location_bubble.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/messenger_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';

class ChatThreadPage extends ConsumerStatefulWidget {
  const ChatThreadPage({super.key, required this.chatId, required this.title, this.photo, this.groupId});

  final String chatId;
  final String title;
  final String? photo;

  /// Set for a group chat. It shows who sent each message and opens the group page from the title.
  final String? groupId;

  @override
  ConsumerState<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends ConsumerState<ChatThreadPage> {
  final TextEditingController _text = TextEditingController();
  final ScrollController _scroll = ScrollController();
  List<ChatMessageModel> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  bool _typing = false;
  Timer? _typingOff;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _slow;
  StreamSubscription<ChatEvent>? _events;

  // The live location this phone is sharing from this page, if any.
  String? _liveMessageId;
  DateTime? _liveUntil;
  StreamSubscription<DevicePosition>? _liveSub;
  DateTime _lastLiveSent = DateTime.fromMillisecondsSinceEpoch(0);

  String get _me => ref.read(userProvider).user?.id ?? '';

  @override
  void initState() {
    super.initState();
    _load();
    final rt = ref.read(messengerRealtimeProvider);
    _events = rt.events.listen(_onEvent);
    _slow = Timer.periodic(const Duration(seconds: 20), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _events?.cancel();
    _slow?.cancel();
    _typingOff?.cancel();
    _liveSub?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    try {
      final list = await ref.read(messengerApiProvider).messages(widget.chatId);
      if (!mounted) return;
      final grew = list.length != _messages.length;
      setState(() {
        _messages = list;
        _error = null;
      });
      if (grew) _toBottom();
      ref.read(messengerApiProvider).markRead(widget.chatId).catchError((Object _) {});
    } catch (e) {
      if (mounted && !quiet) setState(() => _error = describeServiceError(e));
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  void _onEvent(ChatEvent e) {
    if (!mounted) return;
    if (e is MessageArrived && e.message.chatId == widget.chatId) {
      if (_messages.any((m) => m.id == e.message.id)) return;
      setState(() => _messages = [..._messages, e.message]);
      _toBottom();
      ref.read(messengerApiProvider).markRead(widget.chatId).catchError((Object _) {});
    } else if (e is LocationMoved && e.chatId == widget.chatId) {
      setState(() {
        _messages = [for (final m in _messages) m.id == e.messageId ? m.withLocation(e.location) : m];
      });
    } else if (e is PersonTyping && e.chatId == widget.chatId && e.userId != _me) {
      setState(() => _typing = true);
      _typingOff?.cancel();
      _typingOff = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _typing = false);
      });
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  void _typed(String _) {
    final now = DateTime.now();
    if (now.difference(_lastTypingSent) > const Duration(seconds: 3)) {
      _lastTypingSent = now;
      ref.read(messengerRealtimeProvider).typing(widget.chatId);
    }
  }

  Future<void> _send() async {
    final value = _text.text.trim();
    if (value.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final sent = await ref.read(messengerApiProvider).sendText(widget.chatId, value);
      _text.clear();
      if (!mounted) return;
      if (!_messages.any((m) => m.id == sent.id)) setState(() => _messages = [..._messages, sent]);
      _toBottom();
    } catch (e) {
      Helpers.showToast(describeServiceError(e), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _shareLocation({required int liveMinutes}) async {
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
            widget.chatId,
            here.point,
            label: liveMinutes > 0 ? 'Live location' : (label == null || label.isEmpty ? 'My location' : label),
            address: address,
            accuracy: here.accuracy,
            liveMinutes: liveMinutes,
          );
      if (!mounted) return;
      setState(() => _messages = [..._messages, sent]);
      _toBottom();
      if (liveMinutes > 0) _beginLive(sent.id, liveMinutes);
    } catch (e) {
      Helpers.showToast(e is LocationUnavailable ? e.message : describeServiceError(e), isError: true);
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
        // 410 means the share already ended on the server. Stop quietly.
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

  void _attachSheet() {
    final p = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.place_outlined, color: p.primary),
              title: const Text('Send my location'),
              subtitle: const Text('A pin that stays in the chat'),
              onTap: () {
                Navigator.pop(ctx);
                _shareLocation(liveMinutes: 0);
              },
            ),
            ListTile(
              leading: Icon(Icons.share_location, color: p.primary),
              title: const Text('Share live location for 15 minutes'),
              onTap: () {
                Navigator.pop(ctx);
                _shareLocation(liveMinutes: 15);
              },
            ),
            ListTile(
              leading: Icon(Icons.share_location, color: p.primary),
              title: const Text('Share live location for 1 hour'),
              onTap: () {
                Navigator.pop(ctx);
                _shareLocation(liveMinutes: 60);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openGroup() async {
    final left = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => GroupInfoPage(groupId: widget.groupId!)),
    );
    if (left == true && mounted) Navigator.of(context).pop();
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
        titleSpacing: 0,
        actions: const [BrandBadge.appBar()],
        title: InkWell(
          onTap: widget.groupId == null ? null : _openGroup,
          child: Row(
          children: [
            ChatAvatar(name: widget.title, photo: widget.photo, radius: 17),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  if (_typing)
                    Text('typing...', style: TextStyle(fontSize: 12, color: p.primary))
                  else if (widget.groupId != null)
                    Text('Tap for group info', style: TextStyle(fontSize: 12, color: p.textMuted)),
                ],
              ),
            ),
          ],
          ),
        ),
      ),
      body: Column(
        children: [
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
          Expanded(child: _body(context)),
          _composer(context),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final p = context.palette;
    if (_loading) return Center(child: CircularProgressIndicator(color: p.primary));
    if (_error != null && _messages.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, style: TextStyle(color: p.danger))));
    }
    if (_messages.isEmpty) {
      return Center(child: Text('Say hello. Your messages and shared places show up here.', style: TextStyle(color: p.textMuted)));
    }
    final me = _me;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final m = _messages[i];
        final mine = m.senderId == me;
        return Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
            decoration: BoxDecoration(
              color: mine ? p.primary : p.surface,
              borderRadius: BorderRadius.circular(p.radius),
              border: mine ? null : Border.all(color: p.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.groupId != null && !mine && m.senderName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(m.senderName, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.primary)),
                    ),
                  ),
                if (m.deleted)
                  Text('This message was deleted', style: TextStyle(fontStyle: FontStyle.italic, color: mine ? p.onPrimary : p.textMuted))
                else if (m.isLocation)
                  LocationBubble(location: m.location!, mine: mine)
                else
                  Text(m.content, style: TextStyle(color: mine ? p.onPrimary : p.textStrong, height: 1.35)),
                const SizedBox(height: 3),
                Text(
                  _hm(m.createdAt),
                  style: TextStyle(fontSize: 10.5, color: (mine ? p.onPrimary : p.textMuted).withValues(alpha: 0.75)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _hm(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  Widget _composer(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.outline))),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(tooltip: 'Share a place', onPressed: _attachSheet, icon: Icon(Icons.add_location_alt_outlined, color: p.primary)),
            Expanded(
              child: TextField(
                controller: _text,
                onChanged: _typed,
                onSubmitted: (_) => _send(),
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                style: TextStyle(color: p.textStrong),
                decoration: InputDecoration(
                  hintText: 'Write a message',
                  filled: true,
                  fillColor: p.surfaceAlt,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: p.primary, foregroundColor: p.onPrimary),
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                  : const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
