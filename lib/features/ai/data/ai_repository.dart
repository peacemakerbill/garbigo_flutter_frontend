import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';

/// Talks to garbigo-ai-service. The person's sign in token goes with every request, and the service uses it to act as
/// the person, so the assistant can never do more than the person could do by hand.
class AiRepository {
  AiRepository(this._dio);

  final Dio _dio;

  Map<String, dynamic> _map(Object? data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  Future<AiStatus> status() async {
    final response = await _dio.get('/ai/status');
    return AiStatus.fromJson(_map(response.data));
  }

  Future<List<AiToolInfo>> tools() async {
    final response = await _dio.get('/ai/tools');
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final t in data)
        if (t is Map) AiToolInfo.fromJson(Map<String, dynamic>.from(t)),
    ];
  }

  Future<AiReply> chat({String? conversationId, required String message}) async {
    final response = await _dio.post('/ai/chat', data: {
      if (conversationId != null) 'conversationId': conversationId,
      'message': message,
    });
    return AiReply.fromJson(_map(response.data));
  }

  Future<AiReply> confirm(String actionId, {required bool acknowledged}) async {
    final response = await _dio.post('/ai/actions/$actionId/confirm', data: {'acknowledged': acknowledged});
    return AiReply.fromJson(_map(response.data));
  }

  Future<AiReply> cancel(String actionId) async {
    final response = await _dio.post('/ai/actions/$actionId/cancel');
    return AiReply.fromJson(_map(response.data));
  }

  Future<List<AiChatSummary>> conversations() async {
    final response = await _dio.get('/ai/conversations');
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final c in data)
        if (c is Map) AiChatSummary.fromJson(Map<String, dynamic>.from(c)),
    ];
  }

  Future<AiTranscript> conversation(String id) async {
    final response = await _dio.get('/ai/conversations/$id');
    final json = _map(response.data);
    final messages = <AiMessage>[];
    var n = 0;
    for (final m in (json['messages'] as List? ?? const [])) {
      if (m is! Map) continue;
      messages.add(AiMessage(
        id: 'h${n++}',
        sender: m['role'] == 'user' ? AiSender.user : AiSender.assistant,
        text: (m['text'] ?? '').toString(),
        at: DateTime.tryParse((m['at'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      ));
    }
    return AiTranscript(
      id: (json['id'] ?? id).toString(),
      title: (json['title'] ?? 'Chat').toString(),
      messages: messages,
      pending: json['pending'] is Map ? AiPending.fromJson(Map<String, dynamic>.from(json['pending'] as Map)) : null,
    );
  }

  Future<void> deleteConversation(String id) => _dio.delete('/ai/conversations/$id');

  Future<void> deleteAll() => _dio.delete('/ai/conversations');
}

final aiRepositoryProvider = Provider<AiRepository>((ref) => AiRepository(ref.watch(aiDioProvider)));
