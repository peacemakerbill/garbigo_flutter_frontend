import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// Small helpers the admin screens share. The services answer with plain JSON, so the screens read it through these
/// instead of a model class per answer, which keeps a missing field from breaking a whole page.

Json obj(dynamic value) => value is Map ? Json.from(value) : <String, dynamic>{};

List<Json> objs(dynamic value) => value is List
    ? value.whereType<Map>().map((row) => Json.from(row)).toList(growable: false)
    : const <Json>[];

List<double> nums(dynamic value) =>
    value is List ? value.map(asDouble).toList(growable: false) : const <double>[];

/// A JSON object of numbers, keeping the order the server sent.
Map<String, double> numMap(dynamic value) {
  if (value is! Map) return const {};
  return {for (final e in value.entries) e.key.toString(): asDouble(e.value)};
}

String text(dynamic value) => value == null ? '' : value.toString();

/// Asks a service for a JSON object and returns null instead of throwing, so one service being down does not blank a
/// whole page.
Future<Json?> getJson(
  WidgetRef ref,
  Provider<Dio> client,
  String path, {
  Map<String, dynamic>? query,
}) async {
  try {
    final body = await sendRequest(ref.read(client), 'GET', path, query: query);
    final parsed = asJson(body);
    return parsed.isEmpty ? null : parsed;
  } catch (_) {
    return null;
  }
}

/// Like [getJson] but lets the error through, for pages that show the reason.
Future<dynamic> getRaw(
  WidgetRef ref,
  Provider<Dio> client,
  String path, {
  Map<String, dynamic>? query,
}) {
  return sendRequest(ref.read(client), 'GET', path, query: query);
}

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "2026-12-04" becomes "4 Dec".
String dayLabel(dynamic iso) {
  final parsed = DateTime.tryParse(text(iso));
  if (parsed == null) return text(iso);
  return '${parsed.day} ${_months[parsed.month - 1]}';
}

/// How long ago, in the shortest honest words.
String ago(dynamic iso) {
  final parsed = iso is DateTime ? iso : DateTime.tryParse(text(iso));
  if (parsed == null) return '';
  final diff = DateTime.now().difference(parsed.toLocal());
  if (diff.inSeconds < 45) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 30) return '${diff.inDays} d ago';
  return '${(diff.inDays / 30).floor()} mo ago';
}

String agoSeconds(num seconds) {
  if (seconds < 45) return 'just now';
  if (seconds < 3600) return '${(seconds / 60).round()} min ago';
  return '${(seconds / 3600).toStringAsFixed(1)} h ago';
}

/// Minutes as "45 min" or "2 h 10 min".
String minutesText(num minutes) {
  if (minutes < 60) return '${minutes.round()} min';
  final hours = minutes ~/ 60;
  final rest = (minutes % 60).round();
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}

/// Escapes one value for a CSV cell.
String csvCell(dynamic value) {
  final raw = text(value);
  if (raw.contains(',') || raw.contains('"') || raw.contains('\n')) {
    return '"${raw.replaceAll('"', '""')}"';
  }
  return raw;
}
