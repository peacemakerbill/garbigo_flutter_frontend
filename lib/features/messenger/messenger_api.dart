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

  /// People who can be messaged, matched on name, username or email.
  Future<List<ChatPerson>> searchPeople(String query) async {
    final r = await _dio.get('/api/users/search', queryParameters: {'query': query});
    return _list(r.data).map(ChatPerson.fromJson).toList();
  }

  /// Makes a group with [memberIds] in it and the caller as its owner.
  Future<GroupDetails> createGroup(String name, {String description = '', List<String> memberIds = const []}) async {
    final r = await _dio.post('/api/groups', queryParameters: {
      'name': name,
      if (description.trim().isNotEmpty) 'description': description.trim(),
      if (memberIds.isNotEmpty) 'memberIds': memberIds,
    });
    return GroupDetails.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  Future<GroupDetails> group(String groupId) async {
    final r = await _dio.get('/api/groups/$groupId');
    return GroupDetails.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  Future<void> addMembers(String groupId, List<String> userIds) => _dio.post('/api/groups/$groupId/members/bulk', data: userIds);

  Future<void> removeMember(String groupId, String userId) => _dio.delete('/api/groups/$groupId/members/$userId');

  Future<void> makeAdmin(String groupId, String userId) => _dio.post('/api/groups/$groupId/admins', queryParameters: {'userId': userId});

  Future<void> removeAdmin(String groupId, String userId) => _dio.delete('/api/groups/$groupId/admins/$userId');

  Future<void> rename(String groupId, String name) => _dio.put('/api/groups/$groupId/name', queryParameters: {'name': name});

  Future<void> describe(String groupId, String description) =>
      _dio.put('/api/groups/$groupId/description', queryParameters: {'description': description});

  /// An owner has to name [newOwnerId] before leaving a group that still has other people in it.
  Future<void> leave(String groupId, {String? newOwnerId}) =>
      _dio.post('/api/groups/$groupId/leave', queryParameters: {if (newOwnerId != null) 'newOwnerId': newOwnerId});
}

final messengerApiProvider = Provider<MessengerApi>((ref) => MessengerApi(ref.watch(messengerDioProvider)));
