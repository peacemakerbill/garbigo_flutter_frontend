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

/// A message changed on the server: edited, deleted for everyone, or delivered and read.
class DeliveryChanged extends ChatEvent {
  const DeliveryChanged(this.messageId, this.chatId, this.status);
  final String messageId;
  final String chatId;
  final String status;
}

class ReadReceipt extends ChatEvent {
  const ReadReceipt(this.messageId, this.chatId, this.readBy);
  final String messageId;
  final String chatId;
  final String readBy;
}

class ReactionsChanged extends ChatEvent {
  const ReactionsChanged(this.messageId, this.chatId, this.reactions);
  final String messageId;
  final String chatId;
  final Map<String, List<String>> reactions;
}

/// A live call event from /user/queue/calls: someone is calling, joined, left, the call ended and so on. The calls feature
/// reads the JSON itself, see features/calls/call_controller.dart.
class CallEventArrived extends ChatEvent {
  const CallEventArrived(this.json);
  final Map<String, dynamic> json;
}

/// A group was renamed, or people joined or left it.
class GroupsChanged extends ChatEvent {
  const GroupsChanged();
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
      destinations: const [
        '/user/queue/messages',
        '/user/queue/locations',
        '/user/queue/typing',
        '/user/queue/delivery-status',
        '/user/queue/read-receipts',
        '/user/queue/reactions',
        '/user/queue/groups',
        '/user/queue/calls',
      ],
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

  /// Tells the caller this phone is ringing, so their screen changes from Calling to Ringing.
  void callRinging(String callId) => _stomp.sendJson('/app/call.ringing', {'callId': callId});

  void _onFrame(StompFrame f) {
    try {
      final data = jsonDecode(f.body);
      if (data is! Map) return;
      final json = Map<String, dynamic>.from(data);
      final dest = f.headers['destination'] ?? '';
      if (dest.endsWith('/queue/calls')) {
        _events.add(CallEventArrived(json));
      } else if (dest.endsWith('/queue/messages')) {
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
      } else if (dest.endsWith('/queue/delivery-status')) {
        final state = (json['deliveryState'] ?? '').toString();
        if (state.isNotEmpty) _events.add(DeliveryChanged((json['messageId'] ?? '').toString(), (json['chatId'] ?? '').toString(), state));
      } else if (dest.endsWith('/queue/read-receipts')) {
        _events.add(ReadReceipt((json['messageId'] ?? '').toString(), (json['chatId'] ?? '').toString(), (json['readBy'] ?? '').toString()));
      } else if (dest.endsWith('/queue/reactions')) {
        final out = <String, List<String>>{};
        final raw = json['reactions'];
        if (raw is Map) {
          raw.forEach((k, v) {
            if (v is List && v.isNotEmpty) out[k.toString()] = v.map((e) => e.toString()).toList();
          });
        }
        _events.add(ReactionsChanged((json['messageId'] ?? '').toString(), (json['chatId'] ?? '').toString(), out));
      } else if (dest.endsWith('/queue/groups')) {
        _events.add(const GroupsChanged());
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
