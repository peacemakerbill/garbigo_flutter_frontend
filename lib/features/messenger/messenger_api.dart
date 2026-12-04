import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/messenger/messenger_models.dart';
import 'package:latlong2/latlong.dart';

/// REST calls to the Garbigo messenger service. Live delivery uses the STOMP socket, see messenger_realtime.dart.
class MessengerApi {
  MessengerApi(this._dio);

  final Dio _dio;

  List<Map<String, dynamic>> _list(dynamic data) =>
      (data as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  Future<List<ChatSummary>> chats() async {
    final r = await _dio.get('/api/chats');
    return _list(r.data).map(ChatSummary.fromJson).toList();
  }

  /// Opens the one to one chat with a user, creating it the first time.
  Future<String> openPrivate(String userId) async {
    final r = await _dio.post('/api/chats/private', data: {'otherUserId': userId});
    return (r.data as Map)['id'].toString();
  }

  /// Newest page first on the server, so the list is reversed to read top to bottom.
  Future<List<ChatMessageModel>> messages(String chatId, {int page = 0, int size = 50}) async {
    final r = await _dio.get('/api/messages/chat/$chatId', queryParameters: {'page': page, 'size': size});
    final list = _list(r.data).map(ChatMessageModel.fromJson).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  Future<ChatMessageModel> sendText(String chatId, String text) async {
    final r = await _dio.post('/api/messages', data: {'chatId': chatId, 'content': text, 'messageType': 'TEXT'});
    return ChatMessageModel.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// Sends a pin, or a live location when [liveMinutes] is more than zero.
  Future<ChatMessageModel> sendLocation(
    String chatId,
    LatLng point, {
    String? label,
    String? address,
    double? accuracy,
    int liveMinutes = 0,
  }) async {
    final r = await _dio.post('/api/messages', data: {
      'chatId': chatId,
      'messageType': 'LOCATION',
      'latitude': point.latitude,
      'longitude': point.longitude,
      if (accuracy != null) 'accuracyMeters': accuracy,
      if (label != null && label.isNotEmpty) 'locationLabel': label,
      if (address != null && address.isNotEmpty) 'locationAddress': address,
      if (liveMinutes > 0) 'liveMinutes': liveMinutes,
    });
    return ChatMessageModel.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  Future<void> moveLive(String messageId, LatLng point, {double? accuracy}) => _dio.put(
        '/api/messages/$messageId/location',
        data: {'latitude': point.latitude, 'longitude': point.longitude, if (accuracy != null) 'accuracyMeters': accuracy},
      );

  Future<void> stopLive(String messageId) => _dio.delete('/api/messages/$messageId/location');

  Future<void> markRead(String chatId) => _dio.post('/api/chats/$chatId/read');
}

final messengerApiProvider = Provider<MessengerApi>((ref) => MessengerApi(ref.watch(messengerDioProvider)));
