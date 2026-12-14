import 'dart:typed_data';

/// A file type a document can be downloaded as.
class AiDocFormat {
  const AiDocFormat({required this.ext, required this.label, required this.mime});

  final String ext;
  final String label;
  final String mime;

  factory AiDocFormat.fromJson(Map<String, dynamic> json) => AiDocFormat(
        ext: (json['ext'] ?? '').toString(),
        label: (json['label'] ?? '').toString(),
        mime: (json['mime'] ?? '').toString(),
      );
}

List<AiDocFormat> _formats(Object? raw) => [
      for (final f in (raw as List? ?? const []))
        if (f is Map) AiDocFormat.fromJson(Map<String, dynamic>.from(f)),
    ];

/// A document the assistant made. Its content stays on the server, and every file type is drawn from it on request.
class AiDocument {
  const AiDocument({
    required this.id,
    required this.title,
    required this.fileName,
    required this.pages,
    required this.rows,
    required this.theme,
    required this.design,
    required this.formats,
    required this.messageSeq,
    required this.createdAt,
  });

  final String id;
  final String title;

  /// The name without an extension.
  final String fileName;
  final int pages;
  final int rows;
  final String theme;

  /// The design in use: theme, accent, font, layout, tableLook, orientation, cover, pageNumbers and so on.
  final Map<String, dynamic> design;
  final List<AiDocFormat> formats;
  final int messageSeq;
  final DateTime createdAt;

  String fileFor(String ext) => '${fileName.isEmpty ? 'document' : fileName}.$ext';

  AiDocFormat? format(String ext) {
    for (final f in formats) {
      if (f.ext == ext) return f;
    }
    return null;
  }

  factory AiDocument.fromJson(Map<String, dynamic> json) => AiDocument(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? 'Document').toString(),
        fileName: (json['fileName'] ?? '').toString(),
        pages: (json['pages'] as num?)?.toInt() ?? 1,
        rows: (json['rows'] as num?)?.toInt() ?? 0,
        theme: (json['theme'] ?? 'garbigo').toString(),
        design: json['design'] is Map ? Map<String, dynamic>.from(json['design'] as Map) : <String, dynamic>{},
        formats: _formats(json['formats']),
        messageSeq: (json['messageSeq'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      );
}

List<AiDocument> parseAiDocuments(Object? raw) => [
      for (final d in (raw as List? ?? const []))
        if (d is Map) AiDocument.fromJson(Map<String, dynamic>.from(d)),
    ];

/// One of the looks a document can have.
class AiTheme {
  const AiTheme({
    required this.id,
    required this.name,
    required this.description,
    required this.accent,
    required this.paper,
    required this.dark,
    required this.layout,
    required this.font,
  });

  final String id;
  final String name;
  final String description;

  /// A colour as #RRGGBB.
  final String accent;
  final String paper;
  final bool dark;
  final String layout;
  final String font;

  factory AiTheme.fromJson(Map<String, dynamic> json) => AiTheme(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        accent: (json['accent'] ?? '#0E5A3A').toString(),
        paper: (json['paper'] ?? '#FFFFFF').toString(),
        dark: json['dark'] == true,
        layout: (json['layout'] ?? '').toString(),
        font: (json['font'] ?? '').toString(),
      );
}

/// One setting. The server sends the list, and the app draws the screen from it.
class AiField {
  const AiField({
    required this.key,
    required this.group,
    required this.label,
    required this.help,
    required this.type,
    required this.options,
    this.min,
    this.max,
    this.maxLength,
    this.defaultValue,
    this.fromEnvironment = false,
  });

  final String key;
  final String group;
  final String label;
  final String help;

  /// bool, int, text, longtext, enum, list, color or tools.
  final String type;
  final List<String> options;
  final int? min;
  final int? max;
  final int? maxLength;
  final Object? defaultValue;

  /// The starting value comes from the server's environment. Changing it here overrides it.
  final bool fromEnvironment;

  factory AiField.fromJson(Map<String, dynamic> json) => AiField(
        key: (json['key'] ?? '').toString(),
        group: (json['group'] ?? 'General').toString(),
        label: (json['label'] ?? '').toString(),
        help: (json['help'] ?? '').toString(),
        type: (json['type'] ?? 'text').toString(),
        options: [for (final o in (json['options'] as List? ?? const [])) o.toString()],
        min: (json['min'] as num?)?.toInt(),
        max: (json['max'] as num?)?.toInt(),
        maxLength: (json['maxLength'] as num?)?.toInt(),
        defaultValue: json['default'],
        fromEnvironment: json['fromEnvironment'] == true,
      );
}

List<AiField> _fields(Object? raw) => [
      for (final f in (raw as List? ?? const []))
        if (f is Map) AiField.fromJson(Map<String, dynamic>.from(f)),
    ];

/// The state of the mail account. The password is never sent.
class AiMailStatus {
  const AiMailStatus({
    required this.configured,
    required this.enabled,
    required this.ready,
    required this.host,
    required this.port,
    required this.username,
    required this.from,
    this.problem,
  });

  final bool configured;
  final bool enabled;
  final bool ready;
  final String host;
  final int port;
  final String username;
  final String from;
  final String? problem;

  factory AiMailStatus.fromJson(Map<String, dynamic> json) => AiMailStatus(
        configured: json['configured'] == true,
        enabled: json['enabled'] == true,
        ready: json['ready'] == true,
        host: (json['host'] ?? '').toString(),
        port: (json['port'] as num?)?.toInt() ?? 0,
        username: (json['username'] ?? '').toString(),
        from: (json['from'] ?? '').toString(),
        problem: json['problem']?.toString(),
      );
}

/// Personal settings, or the administrator's, together with the fields that describe them.
class AiSettingsView {
  const AiSettingsView({
    required this.values,
    required this.fields,
    required this.themes,
    required this.formats,
    required this.allowCustomDesign,
    required this.emailAvailable,
    required this.changed,
    this.mail,
  });

  final Map<String, dynamic> values;
  final List<AiField> fields;
  final List<AiTheme> themes;
  final List<AiDocFormat> formats;
  final bool allowCustomDesign;
  final bool emailAvailable;

  /// Administrator view only: the keys that were changed from the default.
  final List<String> changed;
  final AiMailStatus? mail;

  bool flag(String key, {bool fallback = false}) {
    final v = values[key];
    return v is bool ? v : fallback;
  }

  String text(String key, {String fallback = ''}) {
    final v = values[key];
    return v is String && v.isNotEmpty ? v : fallback;
  }

  AiTheme? theme(String id) {
    for (final t in themes) {
      if (t.id == id) return t;
    }
    return null;
  }

  factory AiSettingsView.fromJson(Map<String, dynamic> json) => AiSettingsView(
        values: json['values'] is Map ? Map<String, dynamic>.from(json['values'] as Map) : <String, dynamic>{},
        fields: _fields(json['fields']),
        themes: [
          for (final t in (json['themes'] as List? ?? const []))
            if (t is Map) AiTheme.fromJson(Map<String, dynamic>.from(t)),
        ],
        formats: _formats(json['formats']),
        allowCustomDesign: json['allowCustomDesign'] != false,
        emailAvailable: json['emailAvailable'] == true,
        changed: [for (final c in (json['changed'] as List? ?? const [])) c.toString()],
        mail: json['mail'] is Map ? AiMailStatus.fromJson(Map<String, dynamic>.from(json['mail'] as Map)) : null,
      );
}

/// A tool as the administrator sees it, with whether it is switched off.
class AiAdminTool {
  const AiAdminTool({
    required this.name,
    required this.description,
    required this.risk,
    required this.disabled,
  });

  final String name;
  final String description;
  final String risk;
  final bool disabled;

  factory AiAdminTool.fromJson(Map<String, dynamic> json) => AiAdminTool(
        name: (json['name'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        risk: (json['risk'] ?? 'READ').toString(),
        disabled: json['disabled'] == true,
      );
}

/// One line of the email log.
class AiEmailRow {
  const AiEmailRow({
    required this.to,
    required this.subject,
    required this.status,
    required this.userEmail,
    required this.at,
    this.error,
    this.attachments = '',
  });

  final String to;
  final String subject;
  final String status;
  final String userEmail;
  final DateTime at;
  final String? error;
  final String attachments;

  bool get sent => status == 'SENT';

  factory AiEmailRow.fromJson(Map<String, dynamic> json) {
    final at = json['at'];
    DateTime when = DateTime.now();
    if (at is String) {
      when = DateTime.tryParse(at)?.toLocal() ?? when;
    } else if (at is num) {
      when = DateTime.fromMillisecondsSinceEpoch((at * 1000).round(), isUtc: true).toLocal();
    }
    return AiEmailRow(
      to: (json['to'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      userEmail: (json['userEmail'] ?? '').toString(),
      at: when,
      error: json['error']?.toString(),
      attachments: (json['attachments'] ?? '').toString(),
    );
  }
}

/// A file made by the service, ready to be saved.
class AiFile {
  const AiFile(this.fileName, this.bytes);

  final String fileName;
  final Uint8List bytes;
}

/// A problem with a plain sentence the person can read.
class AiFailure implements Exception {
  const AiFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One AI provider the service can use, as the administrator's Model provider screen shows it. The key itself is never
/// sent, only whether the server has one.
class AiLlmProvider {
  const AiLlmProvider({
    required this.id,
    required this.label,
    required this.configured,
    required this.keyEnv,
    required this.baseUrl,
    required this.model,
    required this.defaultModel,
    required this.suggested,
    required this.note,
    required this.active,
    required this.fallback,
  });

  final String id;
  final String label;
  final bool configured;
  final String keyEnv;
  final String baseUrl;
  final String model;
  final String defaultModel;
  final List<String> suggested;
  final String note;
  final bool active;
  final bool fallback;

  factory AiLlmProvider.fromJson(Map<String, dynamic> json) => AiLlmProvider(
        id: (json['id'] ?? '').toString(),
        label: (json['label'] ?? '').toString(),
        configured: json['configured'] == true,
        keyEnv: (json['keyEnv'] ?? '').toString(),
        baseUrl: (json['baseUrl'] ?? '').toString(),
        model: (json['model'] ?? '').toString(),
        defaultModel: (json['defaultModel'] ?? '').toString(),
        suggested: [for (final m in (json['suggested'] as List? ?? const [])) m.toString()],
        note: (json['note'] ?? '').toString(),
        active: json['active'] == true,
        fallback: json['fallback'] == true,
      );
}

class AiLlmOverview {
  const AiLlmOverview({required this.active, required this.activeModel, required this.providers, this.fallback});

  final String active;
  final String activeModel;
  final String? fallback;
  final List<AiLlmProvider> providers;

  AiLlmProvider? get activeProvider {
    for (final p in providers) {
      if (p.id == active) return p;
    }
    return null;
  }

  factory AiLlmOverview.fromJson(Map<String, dynamic> json) => AiLlmOverview(
        active: (json['active'] ?? '').toString(),
        activeModel: (json['activeModel'] ?? '').toString(),
        fallback: json['fallback']?.toString(),
        providers: [
          for (final p in (json['providers'] as List? ?? const []))
            if (p is Map) AiLlmProvider.fromJson(Map<String, dynamic>.from(p)),
        ],
      );
}

/// How a one message check of a provider went.
class AiLlmTest {
  const AiLlmTest({required this.ok, required this.message, this.detail = '', this.firstWordMs, this.totalMs, this.model = ''});

  final bool ok;
  final String message;
  final String detail;
  final int? firstWordMs;
  final int? totalMs;
  final String model;

  factory AiLlmTest.fromJson(Map<String, dynamic> json) => AiLlmTest(
        ok: json['ok'] == true,
        message: (json['message'] ?? '').toString(),
        detail: (json['detail'] ?? '').toString(),
        firstWordMs: (json['firstWordMs'] as num?)?.toInt(),
        totalMs: (json['totalMs'] as num?)?.toInt(),
        model: (json['model'] ?? '').toString(),
      );
}
