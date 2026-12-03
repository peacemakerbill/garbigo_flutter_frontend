import 'package:dio/dio.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';

typedef Json = Map<String, dynamic>;

/// Pulls the useful payload out of a response body.
///
/// The wallet service wraps everything in `{success, message, data}`, the
/// collection service returns the payload directly. Both shapes land here.
dynamic unwrapBody(dynamic body) {
  if (body is Map && body.containsKey('data') && body.containsKey('success')) {
    return body['data'];
  }
  return body;
}

/// Turns a list, a Spring `Page` or a Spring `PagedModel` into plain rows.
List<Json> extractItems(dynamic body) {
  final payload = unwrapBody(body);
  dynamic rows = payload;
  if (payload is Map) {
    rows = payload['content'] ?? payload['items'] ?? payload['data'];
  }
  if (rows is! List) return const [];
  return rows
      .whereType<Map>()
      .map((row) => Json.from(row))
      .toList(growable: false);
}

/// True when a paged body says there is another page after [pageIndex].
bool hasMorePages(dynamic body, int pageIndex, int pageSize, int received) {
  final payload = unwrapBody(body);
  if (payload is Map) {
    final last = payload['last'];
    if (last is bool) return !last;
    final page = payload['page'];
    if (page is Map) {
      final total = page['totalPages'];
      if (total is num) return pageIndex + 1 < total.toInt();
    }
    final total = payload['totalPages'];
    if (total is num) return pageIndex + 1 < total.toInt();
  }
  return received >= pageSize;
}

Json asJson(dynamic body) {
  final payload = unwrapBody(body);
  if (payload is Map) return Json.from(payload);
  return <String, dynamic>{};
}

Future<dynamic> sendRequest(
  Dio dio,
  String method,
  String path, {
  Map<String, dynamic>? query,
  dynamic body,
}) async {
  final cleanQuery = <String, dynamic>{};
  query?.forEach((key, value) {
    if (value == null) return;
    if (value is String && value.trim().isEmpty) return;
    cleanQuery[key] = value;
  });
  final response = await dio.request<dynamic>(
    path,
    data: body,
    queryParameters: cleanQuery.isEmpty ? null : cleanQuery,
    options: Options(method: method.toUpperCase()),
  );
  return response.data;
}

/// Short message for a toast, preferring what the server said.
String failureMessage(Object error) => describeServiceError(error);
