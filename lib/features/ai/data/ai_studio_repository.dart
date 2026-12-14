import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';

/// The words to show for a problem. Failures from this file already hold a plain sentence.
String aiProblem(Object error) {
  if (error is AiFailure) return error.message;
  return describeServiceError(error);
}

/// Documents, personal settings and the administrator's controls of garbigo-ai-service.
class AiStudioRepository {
  AiStudioRepository(this._dio);

  final Dio _dio;

  Map<String, dynamic> _map(Object? data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  /// A file is asked for as bytes, so an error comes back as bytes too. This reads the sentence out of it.
  AiFailure _failure(DioException e) {
    final data = e.response?.data;
    if (data is List<int>) {
      try {
        final decoded = jsonDecode(utf8.decode(data));
        if (decoded is Map && decoded['message'] is String) return AiFailure(decoded['message'] as String);
      } catch (_) {
        // not JSON, fall through to the general sentence
      }
    }
    return AiFailure(describeServiceError(e));
  }

  // documents

  Future<List<AiDocument>> documents() async {
    final response = await _dio.get('/ai/documents');
    return parseAiDocuments(response.data);
  }

  Future<AiFile> download(AiDocument doc, String ext, {Map<String, String> look = const {}}) async {
    try {
      final response = await _dio.get<List<int>>(
        '/ai/documents/${doc.id}/download',
        queryParameters: {'format': ext, ...look},
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(minutes: 3)),
      );
      return AiFile(doc.fileFor(ext), Uint8List.fromList(response.data ?? const <int>[]));
    } on DioException catch (e) {
      throw _failure(e);
    }
  }

  /// The first page as a picture, or null when the service cannot draw pictures.
  Future<Uint8List?> preview(String id, {int width = 420, Map<String, String> look = const {}}) async {
    try {
      final response = await _dio.get<List<int>>(
        '/ai/documents/$id/preview',
        queryParameters: {'width': width, ...look},
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(seconds: 60)),
      );
      final data = response.data;
      if (response.statusCode == 204 || data == null || data.isEmpty) return null;
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw _failure(e);
    }
  }

  Future<AiDocument> restyle(String id, {String? theme, Map<String, dynamic>? design}) async {
    final response = await _dio.post('/ai/documents/$id/restyle', data: {
      if (theme != null) 'theme': theme,
      if (design != null) 'design': design,
    });
    return AiDocument.fromJson(_map(response.data));
  }

  Future<void> deleteDocument(String id) => _dio.delete('/ai/documents/$id');

  /// The "Email this" button. Pressing it is the person's own decision, so it sends at once.
  Future<String> emailDocument(
    String id, {
    required List<String> to,
    required String subject,
    required String body,
    required List<String> formats,
    String? template,
    bool copyMe = false,
  }) async {
    final response = await _dio.post('/ai/documents/$id/email', data: {
      'to': to,
      'subject': subject,
      'body': body,
      'formats': formats,
      if (template != null && template.isNotEmpty) 'template': template,
      'copyMe': copyMe,
    });
    return (_map(response.data)['message'] ?? 'Email sent.').toString();
  }

  // personal settings

  Future<AiSettingsView> settings() async {
    final response = await _dio.get('/ai/settings');
    return AiSettingsView.fromJson(_map(response.data));
  }

  /// A null value goes back to the default.
  Future<AiSettingsView> saveSettings(Map<String, dynamic> changes) async {
    final response = await _dio.put('/ai/settings', data: {'changes': changes});
    return AiSettingsView.fromJson(_map(response.data));
  }

  Future<AiSettingsView> resetSettings() async {
    final response = await _dio.delete('/ai/settings');
    return AiSettingsView.fromJson(_map(response.data));
  }

  // administrator

  Future<AiSettingsView> adminSettings() async {
    final response = await _dio.get('/ai/admin/settings');
    return AiSettingsView.fromJson(_map(response.data));
  }

  Future<AiSettingsView> saveAdmin(Map<String, dynamic> changes) async {
    final response = await _dio.put('/ai/admin/settings', data: {'changes': changes});
    return AiSettingsView.fromJson(_map(response.data));
  }

  Future<AiSettingsView> resetAdmin() async {
    final response = await _dio.delete('/ai/admin/settings');
    return AiSettingsView.fromJson(_map(response.data));
  }

  Future<List<AiAdminTool>> adminTools() async {
    final response = await _dio.get('/ai/admin/tools');
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final t in data)
        if (t is Map) AiAdminTool.fromJson(Map<String, dynamic>.from(t)),
    ];
  }

  // model providers

  Future<AiLlmOverview> llmOverview() async {
    final response = await _dio.get('/ai/admin/llm');
    return AiLlmOverview.fromJson(_map(response.data));
  }

  /// Sends one short message to a provider. A slow model can take a while, so this waits longer than most calls.
  Future<AiLlmTest> llmTest(String provider, {String? model}) async {
    final response = await _dio.post(
      '/ai/admin/llm/test',
      data: {'provider': provider, if (model != null && model.trim().isNotEmpty) 'model': model.trim()},
      options: Options(receiveTimeout: const Duration(seconds: 90)),
    );
    return AiLlmTest.fromJson(_map(response.data));
  }

  /// The model names the provider lists right now. An empty list comes with the reason.
  Future<({List<String> models, String? error})> llmModels(String provider) async {
    final response = await _dio.get('/ai/admin/llm/models', queryParameters: {'provider': provider});
    final json = _map(response.data);
    return (
      models: [for (final m in (json['models'] as List? ?? const [])) m.toString()],
      error: json['error']?.toString(),
    );
  }

  Future<AiMailStatus> mailStatus() async {
    final response = await _dio.get('/ai/admin/mail');
    return AiMailStatus.fromJson(_map(response.data));
  }

  Future<String> sendTestEmail(String? to) async {
    final response = await _dio.post('/ai/admin/mail/test', data: {if (to != null && to.trim().isNotEmpty) 'to': to.trim()});
    return (_map(response.data)['message'] ?? 'Test email sent.').toString();
  }

  Future<List<AiEmailRow>> emails({int limit = 60}) async {
    final response = await _dio.get('/ai/admin/emails', queryParameters: {'limit': limit});
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final r in data)
        if (r is Map) AiEmailRow.fromJson(Map<String, dynamic>.from(r)),
    ];
  }
}

final aiStudioRepositoryProvider = Provider<AiStudioRepository>((ref) => AiStudioRepository(ref.watch(aiDioProvider)));
