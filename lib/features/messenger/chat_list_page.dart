import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/messenger/chat_thread_page.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/messenger_realtime.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';

String _clock(DateTime? at) {
  if (at == null) return '';
  final now = DateTime.now();
  final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
  if (sameDay) {
    final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
    return '$h:${at.minute.toString().padLeft(2, '0')} ${at.hour < 12 ? 'AM' : 'PM'}';
  }
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${at.day} ${months[at.month - 1]}';
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, required this.name, this.photo, this.online = false, this.radius = 22});

  final String name;
  final String? photo;
  final bool online;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: p.primarySoft,
          backgroundImage: photo == null ? null : NetworkImage(photo!),
          child: photo == null
              ? Text(initialsOf(name), style: TextStyle(color: p.primary, fontWeight: FontWeight.w800, fontSize: radius * 0.7))
              : null,
        ),
        if (online)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: radius * 0.5,
              height: radius * 0.5,
              decoration: BoxDecoration(
                color: p.success,
                shape: BoxShape.circle,
                border: Border.all(color: p.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Every conversation the person is in, newest first, updated as messages arrive.
class ChatListPage extends ConsumerStatefulWidget {
  const ChatListPage({super.key});

  @override
  ConsumerState<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends ConsumerState<ChatListPage> {
  List<ChatSummary>? _chats;
  String? _error;
  bool _loading = true;
  StreamSubscription<ChatEvent>? _events;
  Timer? _slow;

  @override
  void initState() {
    super.initState();
    _load();
    _events = ref.read(messengerRealtimeProvider).events.listen((e) {
      if (e is MessageArrived) _load(quiet: true);
    });
    _slow = Timer.periodic(const Duration(seconds: 45), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _events?.cancel();
    _slow?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet && mounted) setState(() => _loading = true);
    try {
      final chats = await ref.read(messengerApiProvider).chats();
      if (!mounted) return;
      setState(() {
        _chats = chats;
        _error = null;
      });
    } catch (e) {
      if (mounted && !quiet) setState(() => _error = describeServiceError(e));
    } finally {
      if (mounted && !quiet) setState(() => _loading = false);
    }
  }

  Future<void> _open(ChatSummary chat) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChatThreadPage(chatId: chat.id, title: chat.title, photo: chat.photo)),
    );
    _load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading && _chats == null) return const LoadingPane();
    if (_error != null && _chats == null) return ErrorPane(message: _error!, onRetry: _load);
    final chats = _chats ?? const <ChatSummary>[];
    if (chats.isEmpty) {
      return const EmptyPane(
        title: 'No conversations yet',
        message: 'When a collector is assigned to your pickup a chat opens here automatically. You can also message a collector from their request.',
        icon: Icons.chat_bubble_outline,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: chats.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: p.outline),
        itemBuilder: (context, i) {
          final c = chats[i];
          return ListTile(
            onTap: () => _open(c),
            leading: ChatAvatar(name: c.title, photo: c.photo, online: c.online),
            title: Text(
              c.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textStrong, fontWeight: c.unread > 0 ? FontWeight.w800 : FontWeight.w600),
            ),
            subtitle: Text(
              c.preview.isEmpty ? 'No messages yet' : c.preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.unread > 0 ? p.textStrong : p.textMuted),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_clock(c.at), style: TextStyle(color: p.textMuted, fontSize: 12)),
                if (c.unread > 0) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(10)),
                    child: Text('${c.unread}', style: TextStyle(color: p.onPrimary, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
