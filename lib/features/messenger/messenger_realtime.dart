import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:garbigo_frontend/features/messenger/stomp_client.dart';

/// Something that arrived on the socket.
sealed class ChatEvent {
  const ChatEvent();
}

class MessageArrived extends ChatEvent {
  const MessageArrived(this.message);
  final ChatMessageModel message;
}

class LocationMoved extends ChatEvent {
  const LocationMoved(this.messageId, this.chatId, this.location);
  final String messageId;
  final String chatId;
  final SharedLocation location;
}

class PersonTyping extends ChatEvent {
  const PersonTyping(this.chatId, this.userId);
  final String chatId;
  final String userId;
}

/// Keeps one socket open while the person is signed in and fans the events out. Pages listen to [events] and fall back
/// to a slow refresh, so chat still works if the socket cannot connect.
class MessengerRealtime {
  MessengerRealtime(this._token) {
    _stomp = StompClient(
      url: AppConfig.messengerWsUrl,
      token: _token,
      destinations: const ['/user/queue/messages', '/user/queue/locations', '/user/queue/typing'],
    );
    _sub = _stomp.frames.listen(_onFrame);
  }

  final String Function() _token;
  late final StompClient _stomp;
  StreamSubscription<StompFrame>? _sub;
  final StreamController<ChatEvent> _events = StreamController<ChatEvent>.broadcast();

  Stream<ChatEvent> get events => _events.stream;
  Stream<bool> get connection => _stomp.connection;
  bool get isConnected => _stomp.isConnected;

  void start() => _stomp.connect();

  void typing(String chatId) => _stomp.sendJson('/app/chat.typing', {'chatId': chatId});

  void _onFrame(StompFrame f) {
    try {
      final data = jsonDecode(f.body);
      if (data is! Map) return;
      final json = Map<String, dynamic>.from(data);
      final dest = f.headers['destination'] ?? '';
      if (dest.endsWith('/queue/messages')) {
        _events.add(MessageArrived(ChatMessageModel.fromJson(json)));
      } else if (dest.endsWith('/queue/locations')) {
        final loc = json['location'];
        if (loc is Map) {
          _events.add(LocationMoved(
            (json['messageId'] ?? '').toString(),
            (json['chatId'] ?? '').toString(),
            SharedLocation.fromJson(Map<String, dynamic>.from(loc)),
          ));
        }
      } else if (dest.endsWith('/queue/typing')) {
        _events.add(PersonTyping((json['chatId'] ?? '').toString(), (json['senderId'] ?? '').toString()));
      }
    } catch (_) {
      // A frame the app does not understand is skipped, never fatal.
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _stomp.close();
    await _events.close();
  }
}

/// Rebuilt whenever the signed in token changes, so signing out and in as someone else opens a fresh socket.
final messengerRealtimeProvider = Provider<MessengerRealtime>((ref) {
  final token = ref.watch(authProvider.select((s) => s.token)) ?? '';
  final rt = MessengerRealtime(() => token);
  if (token.isNotEmpty) rt.start();
  ref.onDispose(rt.dispose);
  return rt;
});
