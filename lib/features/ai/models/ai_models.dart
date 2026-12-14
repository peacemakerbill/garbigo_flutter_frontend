import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';

/// A starter question and the state of the assistant for the signed in person.
class AiStatus {
  const AiStatus({
    required this.ready,
    required this.name,
    required this.role,
    required this.toolCount,
    required this.suggestions,
    this.notice,
    this.assistantName = 'Garbigo AI',
    this.greeting = '',
    this.documents = false,
    this.email = false,
  });

  final bool ready;
  final String name;
  final String role;
  final int toolCount;
  final List<String> suggestions;

  /// Why the assistant cannot be used right now, when it cannot.
  final String? notice;

  /// What the administrators call the assistant, and the line they want people to see first.
  final String assistantName;
  final String greeting;

  /// Whether this person can ask for documents and for email.
  final bool documents;
  final bool email;

  factory AiStatus.fromJson(Map<String, dynamic> json) {
    return AiStatus(
      ready: json['ready'] == true,
      name: (json['name'] ?? '').toString(),
      role: (json['role'] ?? '').toString(),
      toolCount: (json['toolCount'] as num?)?.toInt() ?? 0,
      suggestions: [for (final s in (json['suggestions'] as List? ?? const [])) s.toString()],
      notice: json['notice']?.toString(),
      assistantName: ((json['assistantName'] ?? '').toString().trim().isEmpty) ? 'Garbigo AI' : json['assistantName'].toString().trim(),
      greeting: (json['greeting'] ?? '').toString().trim(),
      documents: json['documents'] == true,
      email: json['email'] == true,
    );
  }
}

class AiDetail {
  const AiDetail(this.label, this.value);

  final String label;
  final String value;
}

/// A change the assistant has prepared and is waiting for the person to confirm.
class AiPending {
  const AiPending({
    required this.id,
    required this.tool,
    required this.risk,
    required this.summary,
    required this.details,
    required this.requiresAcknowledgement,
    required this.expiresAt,
  });

  final String id;
  final String tool;
  final String risk;
  final String summary;
  final List<AiDetail> details;
  final bool requiresAcknowledgement;
  final DateTime expiresAt;

  bool get isMoney => risk == 'MONEY';

  factory AiPending.fromJson(Map<String, dynamic> json) {
    return AiPending(
      id: (json['id'] ?? '').toString(),
      tool: (json['tool'] ?? '').toString(),
      risk: (json['risk'] ?? 'WRITE').toString(),
      summary: (json['summary'] ?? '').toString(),
      details: [
        for (final d in (json['details'] as List? ?? const []))
          if (d is Map) AiDetail((d['label'] ?? '').toString(), (d['value'] ?? '').toString()),
      ],
      requiresAcknowledgement: json['requiresAcknowledgement'] == true,
      expiresAt: DateTime.tryParse((json['expiresAt'] ?? '').toString())?.toLocal() ??
          DateTime.now().add(const Duration(minutes: 5)),
    );
  }
}

class AiStep {
  const AiStep({required this.tool, required this.label, required this.ok});

  final String tool;
  final String label;
  final bool ok;

  factory AiStep.fromJson(Map<String, dynamic> json) => AiStep(
        tool: (json['tool'] ?? '').toString(),
        label: (json['label'] ?? '').toString(),
        ok: json['ok'] != false,
      );
}

class AiActionResult {
  const AiActionResult({required this.actionId, required this.tool, required this.ok, required this.status});

  final String actionId;
  final String tool;
  final bool ok;
  final String status;

  factory AiActionResult.fromJson(Map<String, dynamic> json) => AiActionResult(
        actionId: (json['actionId'] ?? '').toString(),
        tool: (json['tool'] ?? '').toString(),
        ok: json['ok'] == true,
        status: (json['status'] ?? '').toString(),
      );
}

/// What the service sends back for one chat turn or one decision.
class AiReply {
  const AiReply({
    required this.conversationId,
    required this.title,
    required this.reply,
    required this.steps,
    required this.screens,
    this.pending,
    this.action,
    this.documents = const [],
  });

  final String conversationId;
  final String title;
  final String reply;
  final List<AiStep> steps;
  final List<String> screens;
  final AiPending? pending;
  final AiActionResult? action;
  final List<AiDocument> documents;

  factory AiReply.fromJson(Map<String, dynamic> json) {
    return AiReply(
      conversationId: (json['conversationId'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      reply: (json['reply'] ?? '').toString(),
      steps: [
        for (final s in (json['steps'] as List? ?? const []))
          if (s is Map) AiStep.fromJson(Map<String, dynamic>.from(s)),
      ],
      screens: [for (final s in (json['screens'] as List? ?? const [])) s.toString()],
      pending: json['pending'] is Map ? AiPending.fromJson(Map<String, dynamic>.from(json['pending'] as Map)) : null,
      action: json['action'] is Map ? AiActionResult.fromJson(Map<String, dynamic>.from(json['action'] as Map)) : null,
      documents: parseAiDocuments(json['documents']),
    );
  }
}

/// One event of a streamed answer: `delta` (more words), `reset`, `tool`, `step`, `done` (the whole reply) or `error`.
class AiStreamEvent {
  const AiStreamEvent(this.type, this.data);

  final String type;
  final Map<String, dynamic> data;
}

/// Where a waiting change stands in the chat.
enum AiPendingState { open, working, done, failed, cancelled, expired }

enum AiSender { user, assistant }

class AiMessage {
  const AiMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.at,
    this.steps = const [],
    this.screens = const [],
    this.pending,
    this.pendingState = AiPendingState.open,
    this.isError = false,
    this.retryText,
    this.documents = const [],
  });

  final String id;
  final AiSender sender;
  final String text;
  final DateTime at;
  final List<AiStep> steps;
  final List<String> screens;
  final AiPending? pending;
  final AiPendingState pendingState;
  final bool isError;

  /// For an error bubble: what to send again when the person presses Try again.
  final String? retryText;

  /// Files the assistant made in this turn, shown as cards under the message.
  final List<AiDocument> documents;

  AiMessage withPendingState(AiPendingState state) => AiMessage(
        id: id,
        sender: sender,
        text: text,
        at: at,
        steps: steps,
        screens: screens,
        pending: pending,
        pendingState: state,
        isError: isError,
        retryText: retryText,
        documents: documents,
      );
}

class AiChatSummary {
  const AiChatSummary({required this.id, required this.title, required this.updatedAt});

  final String id;
  final String title;
  final DateTime updatedAt;

  factory AiChatSummary.fromJson(Map<String, dynamic> json) => AiChatSummary(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? 'Chat').toString(),
        updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      );
}

class AiToolInfo {
  const AiToolInfo({required this.name, required this.description, required this.risk});

  final String name;
  final String description;
  final String risk;

  bool get needsConfirmation => risk == 'WRITE' || risk == 'MONEY';

  factory AiToolInfo.fromJson(Map<String, dynamic> json) => AiToolInfo(
        name: (json['name'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        risk: (json['risk'] ?? 'READ').toString(),
      );
}

/// A saved chat opened again: what was said, and any change that still waits for a yes.
class AiTranscript {
  const AiTranscript({required this.id, required this.title, required this.messages, this.pending});

  final String id;
  final String title;
  final List<AiMessage> messages;
  final AiPending? pending;
}
