import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';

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

  /// The same as [chat], but the answer arrives as events while the model writes it, so the first words show at once.
  Stream<AiStreamEvent> chatStream({String? conversationId, required String message}) => _stream('/ai/chat/stream', {
        if (conversationId != null) 'conversationId': conversationId,
        'message': message,
      });

  Stream<AiStreamEvent> confirmStream(String actionId, {required bool acknowledged}) =>
      _stream('/ai/actions/$actionId/confirm/stream', {'acknowledged': acknowledged});

  Stream<AiStreamEvent> cancelStream(String actionId) => _stream('/ai/actions/$actionId/cancel/stream', null);

  /// Reads server sent events. A refusal before the first event (not signed in, too many messages, the assistant is off)
  /// is thrown as the same kind of error the plain calls throw, so the screen words it the same way.
  Stream<AiStreamEvent> _stream(String path, Object? body) async* {
    final response = await _dio.post<ResponseBody>(
      path,
      data: body,
      options: Options(
        responseType: ResponseType.stream,
        headers: {'Accept': 'text/event-stream'},
        validateStatus: (_) => true,
      ),
    );
    final status = response.statusCode ?? 0;
    final source = response.data?.stream;
    if (status != 200 || source == null) {
      final bytes = <int>[];
      if (source != null) {
        await for (final chunk in source) {
          bytes.addAll(chunk);
        }
      }
      Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(bytes));
      } catch (_) {
        decoded = null;
      }
      throw DioException(
        requestOptions: response.requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(requestOptions: response.requestOptions, statusCode: status, data: decoded),
      );
    }

    String? name;
    final data = StringBuffer();
    var has = false;
    AiStreamEvent? finish() {
      if (!has) return null;
      Object? parsed;
      try {
        parsed = jsonDecode(data.toString());
      } catch (_) {
        parsed = null;
      }
      return AiStreamEvent(name ?? 'message', parsed is Map ? Map<String, dynamic>.from(parsed) : <String, dynamic>{});
    }

    await for (final line in source.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.isEmpty) {
        final event = finish();
        if (event != null) yield event;
        name = null;
        data.clear();
        has = false;
      } else if (line.startsWith('event:')) {
        name = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        var piece = line.substring(5);
        if (piece.startsWith(' ')) piece = piece.substring(1);
        if (has) data.write('\n');
        data.write(piece);
        has = true;
      }
    }
    final last = finish();
    if (last != null) yield last;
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
    // A document belongs to the first answer written after it was made, so it shows in the same place as before.
    final documents = parseAiDocuments(json['documents']);
    final seqs = <int>[];
    final messages = <AiMessage>[];
    var n = 0;
    for (final m in (json['messages'] as List? ?? const [])) {
      if (m is! Map) continue;
      seqs.add((m['seq'] as num?)?.toInt() ?? 0);
      messages.add(AiMessage(
        id: 'h${n++}',
        sender: m['role'] == 'user' ? AiSender.user : AiSender.assistant,
        text: (m['text'] ?? '').toString(),
        at: DateTime.tryParse((m['at'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      ));
    }
    if (documents.isNotEmpty) {
      final byMessage = <int, List<AiDocument>>{};
      for (final d in documents) {
        var target = -1;
        for (var i = 0; i < messages.length; i++) {
          if (messages[i].sender == AiSender.assistant && seqs[i] >= d.messageSeq) {
            target = i;
            break;
          }
        }
        if (target < 0) {
          for (var i = messages.length - 1; i >= 0; i--) {
            if (messages[i].sender == AiSender.assistant) {
              target = i;
              break;
            }
          }
        }
        if (target >= 0) byMessage.putIfAbsent(target, () => []).add(d);
      }
      byMessage.forEach((index, docs) {
        final m = messages[index];
        messages[index] = AiMessage(id: m.id, sender: m.sender, text: m.text, at: m.at, documents: docs);
      });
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
