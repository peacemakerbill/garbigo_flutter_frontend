// Forgiving readers for the JSON the messenger service sends about calls.

String? str(Object? v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

String strOr(Object? v, [String fallback = '']) => str(v) ?? fallback;

bool boolOr(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is String) return v.toLowerCase() == 'true';
  return fallback;
}

int intOr(Object? v, [int fallback = 0]) => intOrNull(v) ?? fallback;

int? intOrNull(Object? v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

Map<String, dynamic> asMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> mapList(Object? v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];

List<String> stringList(Object? v) => v is List ? v.map((e) => e.toString()).toList() : <String>[];
