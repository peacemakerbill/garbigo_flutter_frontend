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

  /// Sends text. [replyTo] quotes another message, [mentions] are the people tagged with @, and [mentionAll] tags a whole group.
  Future<ChatMessageModel> sendText(
    String chatId,
    String text, {
    String? replyTo,
    List<String> mentions = const [],
    bool mentionAll = false,
  }) async {
    final body = {
      'chatId': chatId,
      'content': text,
      'messageType': 'TEXT',
      if (mentions.isNotEmpty) 'mentionedUserIds': mentions,
      if (mentionAll) 'mentionAll': true,
    };
    final r = replyTo == null
        ? await _dio.post('/api/messages', data: body)
        : await _dio.post('/api/messages/$replyTo/reply', data: body);
    return ChatMessageModel.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// Sends a file with an optional caption. The server works out whether it is a photo, video, voice note or document.
  Future<ChatMessageModel> sendFile(
    String chatId,
    List<int> bytes,
    String fileName, {
    String caption = '',
    String? replyTo,
    List<String> mentions = const [],
    void Function(int sent, int total)? onProgress,
  }) async {
    final form = FormData.fromMap({
      'chatId': chatId,
      if (caption.trim().isNotEmpty) 'content': caption.trim(),
      for (var i = 0; i < mentions.length; i++) 'mentionedUserIds[$i]': mentions[i],
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    final r = replyTo == null
        ? await _dio.post('/api/messages', data: form, onSendProgress: onProgress)
        : await _dio.post('/api/messages/$replyTo/reply', data: form, onSendProgress: onProgress);
    return ChatMessageModel.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// Changes the text of your own message while the edit window is open.
  Future<ChatMessageModel> edit(String messageId, String text, {List<String> mentions = const [], bool mentionAll = false}) async {
    final r = await _dio.put('/api/messages/$messageId', data: {
      'content': text,
      'mentionedUserIds': mentions,
      'mentionAll': mentionAll,
    });
    return ChatMessageModel.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// Your emoji on a message. It replaces the one you had. The answer is everyone's reactions on that message.
  Future<Map<String, List<String>>> react(String messageId, String emoji) async {
    final r = await _dio.put('/api/messages/$messageId/reaction', data: {'emoji': emoji});
    return _reactions(r.data);
  }

  Future<Map<String, List<String>>> removeReaction(String messageId) async {
    final r = await _dio.delete('/api/messages/$messageId/reaction');
    return _reactions(r.data);
  }

  Map<String, List<String>> _reactions(dynamic data) {
    final out = <String, List<String>>{};
    final raw = data is Map ? data['reactions'] : null;
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is List && v.isNotEmpty) out[k.toString()] = v.map((e) => e.toString()).toList();
      });
    }
    return out;
  }

  Future<void> deleteForEveryone(String messageId) => _dio.delete('/api/messages/$messageId');

  Future<void> deleteForMe(String messageId) => _dio.delete('/api/messages/$messageId/me');

  /// Removes a one to one chat from this person's list. The other person keeps it.
  Future<void> deleteChat(String chatId) => _dio.delete('/api/chats/$chatId');

  Future<void> markUnread(String chatId) => _dio.post('/api/chats/$chatId/unread');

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

  /// Everyone who can be messaged, for browsing a list that is then filtered on the screen as the person types.
  Future<List<ChatPerson>> allPeople({int size = 50}) async {
    final r = await _dio.get('/api/users', queryParameters: {'size': size});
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
