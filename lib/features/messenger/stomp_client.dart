import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

/// One frame received from the server.
class StompFrame {
  const StompFrame(this.command, this.headers, this.body);
  final String command;
  final Map<String, String> headers;
  final String body;
}

/// A small STOMP 1.2 client over a plain WebSocket, enough for the messenger: connect with the JWT, subscribe to the
/// user queues, send a frame, and reconnect with a growing pause when the line drops. It does not use SockJS because
/// the messenger service exposes a raw WebSocket at /ws-messenger.
class StompClient {
  StompClient({required this.url, required this.token, required this.destinations});

  final String url;
  final String Function() token;
  final List<String> destinations;

  final StreamController<StompFrame> _frames = StreamController<StompFrame>.broadcast();
  final StreamController<bool> _state = StreamController<bool>.broadcast();
  WebSocketChannel? _channel;
  Timer? _beat;
  Timer? _retry;
  bool _wanted = false;
  bool _connected = false;
  int _attempt = 0;

  Stream<StompFrame> get frames => _frames.stream;

  /// True while the server has accepted the connection.
  Stream<bool> get connection => _state.stream;
  bool get isConnected => _connected;

  void connect() {
    _wanted = true;
    _open();
  }

  Future<void> _open() async {
    if (!_wanted || _channel != null) return;
    try {
      final channel = WebSocketChannel.connect(Uri.parse(url));
      _channel = channel;
      await channel.ready;
      channel.stream.listen(
        _onData,
        onDone: _lost,
        onError: (Object _) => _lost(),
        cancelOnError: true,
      );
      _send('CONNECT', {
        'accept-version': '1.2',
        'heart-beat': '10000,10000',
        'Authorization': 'Bearer ${token()}',
      });
    } catch (_) {
      _lost();
    }
  }

  void _onData(dynamic data) {
    final text = data is List<int> ? utf8.decode(data) : data.toString();
    for (final raw in text.split('\u0000')) {
      final frame = raw.replaceFirst(RegExp(r'^[\r\n]+'), '');
      if (frame.isEmpty) continue;
      final split = frame.indexOf('\n\n');
      final head = split < 0 ? frame : frame.substring(0, split);
      final body = split < 0 ? '' : frame.substring(split + 2);
      final lines = head.split('\n');
      final headers = <String, String>{};
      for (final line in lines.skip(1)) {
        final i = line.indexOf(':');
        if (i > 0) headers[line.substring(0, i).trim()] = line.substring(i + 1).trim();
      }
      final f = StompFrame(lines.first.trim(), headers, body);
      if (f.command == 'CONNECTED') {
        _attempt = 0;
        _connected = true;
        _state.add(true);
        for (var i = 0; i < destinations.length; i++) {
          _send('SUBSCRIBE', {'id': 'sub-$i', 'destination': destinations[i]});
        }
        _beat?.cancel();
        _beat = Timer.periodic(const Duration(seconds: 10), (_) => _channel?.sink.add('\n'));
      } else if (f.command == 'MESSAGE') {
        _frames.add(f);
      }
    }
  }

  void _send(String command, Map<String, String> headers, [String body = '']) {
    final buffer = StringBuffer(command)..write('\n');
    headers.forEach((k, v) => buffer.write('$k:$v\n'));
    buffer..write('\n')..write(body)..write('\u0000');
    _channel?.sink.add(buffer.toString());
  }

  /// Sends a JSON body to an application destination such as /app/chat.typing.
  void sendJson(String destination, Object body) {
    if (!_connected) return;
    _send('SEND', {'destination': destination, 'content-type': 'application/json'}, jsonEncode(body));
  }

  void _lost() {
    _beat?.cancel();
    final wasConnected = _connected;
    _connected = false;
    _channel?.sink.close();
    _channel = null;
    if (wasConnected) _state.add(false);
    if (!_wanted) return;
    _attempt++;
    final seconds = _attempt > 6 ? 30 : (1 << _attempt);
    _retry?.cancel();
    _retry = Timer(Duration(seconds: seconds), _open);
  }

  Future<void> close() async {
    _wanted = false;
    _retry?.cancel();
    _beat?.cancel();
    _connected = false;
    await _channel?.sink.close();
    _channel = null;
    await _frames.close();
    await _state.close();
  }
}
