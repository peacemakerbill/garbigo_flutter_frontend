import 'package:dio/dio.dart';
import 'package:garbigo_frontend/core/ui/toaster.dart';

/// Turns the answer to every action into a toast, so no screen has to remember to. Reading data (GET) says nothing when it
/// works. When it fails the screen shows the problem where the data would have been.
///
/// A request that should stay quiet carries `extra: {'quiet': true}`, and the paths in [_quietPaths] never speak
/// because they run all the time in the background or are not something the person did on purpose.
class ActionToasts extends Interceptor {
  const ActionToasts();

  static final List<RegExp> _quietPaths = <RegExp>[
    RegExp(r'/messages(/|$)'),
    RegExp(r'/api/calls'),
    RegExp(r'/api/call-settings'),
    RegExp(r'/api/storage-settings'),
    RegExp(r'/api/call-server'),
    RegExp(r'/location'),
    RegExp(r'/read(/|$)'),
    RegExp(r'/typing'),
    RegExp(r'/presence'),
    RegExp(r'/heartbeat'),
    RegExp(r'/refresh'),
    RegExp(r'/signin|/login|/logout|/token'),
    RegExp(r'/search|/lookup|/name-lookup|/check|/query'),
    RegExp(r'/oauth2/'),
    RegExp(r'/profile-views'),
    RegExp(r'/chats/[^/]+/(read|typing)'),
  ];

  static bool _quiet(RequestOptions options) {
    if (options.extra['quiet'] == true) return true;
    final path = options.path;
    return _quietPaths.any((r) => r.hasMatch(path));
  }

  static bool _action(RequestOptions options) {
    final method = options.method.toUpperCase();
    return method == 'POST' || method == 'PUT' || method == 'PATCH' || method == 'DELETE';
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final options = response.requestOptions;
    if (_action(options) && !_quiet(options)) {
      Toaster.show(_successMessage(options, response.data), kind: ToastKind.success, automatic: true);
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    final status = err.response?.statusCode;
    if (_action(options) && !_quiet(options) && status != 401 && err.type != DioExceptionType.cancel) {
      Toaster.show(_failureMessage(err), kind: ToastKind.error, automatic: true);
    }
    handler.next(err);
  }

  static String _successMessage(RequestOptions options, dynamic data) {
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty && message.length <= 140) return message.trim();
    }
    if (data is String && data.trim().isNotEmpty && data.length <= 100 && !data.trimLeft().startsWith('<')) {
      return data.trim();
    }
    switch (options.method.toUpperCase()) {
      case 'DELETE':
        return 'Removed';
      case 'POST':
        return 'Done';
      default:
        return 'Saved';
    }
  }

  static String _failureMessage(DioException error) {
    final data = error.response?.data;
    if (data is Map) {
      for (final key in const ['message', 'error', 'errorMessage', 'detail']) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
    }
    if (data is String && data.trim().isNotEmpty && data.length <= 160 && !data.trimLeft().startsWith('<')) {
      return data.trim();
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'The service took too long to answer. Please try again.';
      case DioExceptionType.connectionError:
        return 'Could not reach the service. Check your connection and that it is running.';
      default:
        break;
    }
    final status = error.response?.statusCode;
    if (status == 403) return 'You do not have permission to do that.';
    if (status == 404) return 'That could not be found.';
    if (status != null) return 'The request failed with status $status.';
    return 'Something went wrong. Please try again.';
  }
}
