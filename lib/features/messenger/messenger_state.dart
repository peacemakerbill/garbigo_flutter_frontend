import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/messenger/messenger_api.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/messenger_realtime.dart';

/// The conversation shown on the right of the messenger.
class OpenChat {
  const OpenChat({required this.id, required this.title, this.photo, this.groupId, this.otherUserId});

  factory OpenChat.of(ChatSummary c) =>
      OpenChat(id: c.id, title: c.title, photo: c.photo, groupId: c.groupId, otherUserId: c.otherUserId);

  final String id;
  final String title;
  final String? photo;
  final String? groupId;
  final String? otherUserId;

  bool get isGroup => groupId != null;
}

/// Which conversation is open. Setting it is how any page opens a chat.
final openChatProvider = StateProvider<OpenChat?>((ref) => null);

/// True while the group or contact details are shown in place of the conversation.
final chatInfoOpenProvider = StateProvider<bool>((ref) => false);

class ChatsState {
  const ChatsState({this.chats, this.loading = true, this.error, this.typing = const {}});

  final List<ChatSummary>? chats;
  final bool loading;
  final String? error;

  /// Chat id to the person typing in it right now.
  final Map<String, String> typing;

  int get unreadTotal => (chats ?? const <ChatSummary>[]).fold<int>(0, (sum, c) => sum + (c.unread > 0 ? c.unread : (c.markedUnread ? 1 : 0)));

  ChatsState copyWith({List<ChatSummary>? chats, bool? loading, String? error, bool clearError = false, Map<String, String>? typing}) => ChatsState(
        chats: chats ?? this.chats,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        typing: typing ?? this.typing,
      );
}

/// Every conversation, newest first, kept current from the socket with a slow refresh behind it. One row per person: if
/// the server ever sends two private chats with the same person, the one with the latest message wins.
class ChatsNotifier extends StateNotifier<ChatsState> {
  ChatsNotifier(this._ref, MessengerRealtime realtime) : super(const ChatsState()) {
    load();
    _events = realtime.events.listen(_onEvent);
    _slow = Timer.periodic(const Duration(seconds: 40), (_) => load(quiet: true));
  }

  final Ref _ref;
  StreamSubscription<ChatEvent>? _events;
  Timer? _slow;
  final Map<String, Timer> _typingOff = {};
  bool _disposed = false;

  String get _me => _ref.read(userProvider).user?.id ?? '';

  @override
  void dispose() {
    _disposed = true;
    _events?.cancel();
    _slow?.cancel();
    for (final t in _typingOff.values) {
      t.cancel();
    }
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet && !_disposed) state = state.copyWith(loading: true);
    try {
      final list = await _ref.read(messengerApiProvider).chats();
      if (_disposed) return;
      state = state.copyWith(chats: _tidy(list), loading: false, clearError: true);
    } catch (e) {
      if (_disposed) return;
      state = state.copyWith(loading: false, error: quiet && state.chats != null ? null : describeServiceError(e));
    }
  }

  List<ChatSummary> _tidy(List<ChatSummary> input) {
    final byPerson = <String, ChatSummary>{};
    final out = <ChatSummary>[];
    for (final c in input) {
      final person = c.isGroup ? null : c.otherUserId;
      if (person == null || person.isEmpty) {
        out.add(c);
        continue;
      }
      final kept = byPerson[person];
      if (kept == null) {
        byPerson[person] = c;
        out.add(c);
        continue;
      }
      final newer = (kept.at == null || (c.at != null && c.at!.isAfter(kept.at!))) ? c : kept;
      final older = identical(newer, c) ? kept : c;
      final merged = newer.copyWith(unread: newer.unread + older.unread, markedUnread: newer.markedUnread || older.markedUnread);
      out[out.indexOf(kept)] = merged;
      byPerson[person] = merged;
    }
    out.sort((a, b) => (b.at ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(a.at ?? DateTime.fromMillisecondsSinceEpoch(0)));
    return out;
  }

  void _onEvent(ChatEvent e) {
    if (_disposed) return;
    if (e is MessageArrived) {
      final list = state.chats;
      final index = list?.indexWhere((c) => c.id == e.message.chatId) ?? -1;
      if (list == null || index < 0) {
        load(quiet: true);
        return;
      }
      final m = e.message;
      final open = _ref.read(openChatProvider)?.id == m.chatId;
      final mine = m.senderId == _me;
      final row = list[index];
      // An edit or a delete arrives as the same message again. It changes the preview but is not new.
      final isLast = row.at != null && !m.createdAt.isBefore(row.at!.subtract(const Duration(seconds: 1)));
      final next = row.copyWith(
        preview: isLast ? m.preview : row.preview,
        at: m.createdAt.isAfter(row.at ?? DateTime.fromMillisecondsSinceEpoch(0)) ? m.createdAt : row.at,
        lastSenderId: isLast ? m.senderId : row.lastSenderId,
        lastSenderName: isLast ? m.senderName : row.lastSenderName,
        lastStatus: isLast ? m.status : row.lastStatus,
        unread: (!mine && !open && m.createdAt.isAfter(row.at ?? DateTime.fromMillisecondsSinceEpoch(0))) ? row.unread + 1 : row.unread,
      );
      state = state.copyWith(chats: _tidy([for (var i = 0; i < list.length; i++) i == index ? next : list[i]]));
    } else if (e is PersonTyping) {
      final typing = {...state.typing, e.chatId: e.userId};
      state = state.copyWith(typing: typing);
      _typingOff[e.chatId]?.cancel();
      _typingOff[e.chatId] = Timer(const Duration(seconds: 4), () {
        if (_disposed) return;
        final next = {...state.typing}..remove(e.chatId);
        state = state.copyWith(typing: next);
      });
    } else if (e is GroupsChanged) {
      load(quiet: true);
    } else if (e is DeliveryChanged || e is ReadReceipt) {
      final chatId = e is DeliveryChanged ? e.chatId : (e as ReadReceipt).chatId;
      final list = state.chats;
      if (list == null) return;
      final status = e is DeliveryChanged ? e.status : 'READ';
      state = state.copyWith(chats: [
        for (final c in list)
          if (c.id == chatId && c.lastSenderId == _me && _rank(status) > _rank(c.lastStatus)) c.copyWith(lastStatus: status) else c
      ]);
    }
  }

  static int _rank(String s) => switch (s) {
        'SENDING' => 0,
        'SENT' => 1,
        'DELIVERED' => 2,
        'READ' => 3,
        _ => 1,
      };

  /// Called when a chat is opened or read, so its badge clears at once.
  void markedRead(String chatId) {
    final list = state.chats;
    if (list == null) return;
    state = state.copyWith(chats: [for (final c in list) c.id == chatId ? c.copyWith(unread: 0, markedUnread: false) : c]);
  }

  Future<void> markRead(String chatId) async {
    markedRead(chatId);
    try {
      await _ref.read(messengerApiProvider).markRead(chatId);
    } catch (_) {
      // The badge comes back on the next refresh if the server did not hear it.
    }
  }

  Future<void> markUnread(String chatId) async {
    final list = state.chats;
    if (list != null) {
      state = state.copyWith(chats: [for (final c in list) c.id == chatId ? c.copyWith(markedUnread: true) : c]);
    }
    await _ref.read(messengerApiProvider).markUnread(chatId);
  }

  /// Removes a one to one chat from this person's list.
  Future<void> delete(String chatId) async {
    await _ref.read(messengerApiProvider).deleteChat(chatId);
    final list = state.chats;
    if (list != null) state = state.copyWith(chats: [for (final c in list) if (c.id != chatId) c]);
    if (_ref.read(openChatProvider)?.id == chatId) {
      _ref.read(openChatProvider.notifier).state = null;
      _ref.read(chatInfoOpenProvider.notifier).state = false;
    }
    load(quiet: true);
  }
}

final chatsProvider = StateNotifierProvider<ChatsNotifier, ChatsState>((ref) {
  final realtime = ref.watch(messengerRealtimeProvider);
  return ChatsNotifier(ref, realtime);
});
