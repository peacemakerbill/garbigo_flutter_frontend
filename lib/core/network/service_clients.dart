import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/core/network/action_toasts.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';

Dio _authorizedClient(Ref ref, String baseUrl) {
  final dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: AppConfig.connectTimeout,
    receiveTimeout: AppConfig.receiveTimeout,
    contentType: 'application/json',
  ));

  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) {
      final token = ref.read(authProvider).token;
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    },
  ));
  dio.interceptors.add(const ActionToasts());

  return dio;
}

/// Auth-service root (profile views, collectors list, ...).
final rootDioProvider = Provider<Dio>(
  (ref) => _authorizedClient(ref, AppConfig.baseUrl),
);

final usersDioProvider = Provider<Dio>(
  (ref) => _authorizedClient(ref, AppConfig.usersBase),
);

final socialDioProvider = Provider<Dio>(
  (ref) => _authorizedClient(ref, AppConfig.socialBase),
);

final collectionDioProvider = Provider<Dio>(
  (ref) => _authorizedClient(ref, AppConfig.collectionBase),
);

final walletDioProvider = Provider<Dio>(
  (ref) => _authorizedClient(ref, AppConfig.walletBase),
);

final c2bDioProvider = Provider<Dio>(
  (ref) => _authorizedClient(ref, AppConfig.c2bBase),
);

final messengerDioProvider = Provider<Dio>(
  (ref) => _authorizedClient(ref, AppConfig.messengerBase),
);

/// Garbigo AI. It does not use the automatic action toasts: the assistant says what it did in the chat itself. Answers can
/// take a while when it looks several things up, so it waits longer than the other services. The UTC offset tells it
/// what "today" and "tomorrow" mean for this person.
final aiDioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(
    baseUrl: AppConfig.aiBase,
    connectTimeout: AppConfig.connectTimeout,
    receiveTimeout: const Duration(seconds: 120),
    contentType: 'application/json',
  ));
  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) {
      final token = ref.read(authProvider).token;
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      options.headers['X-Client-Timezone'] = _utcOffset();
      handler.next(options);
    },
  ));
  return dio;
});

String _utcOffset() {
  final offset = DateTime.now().timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  final hh = (minutes ~/ 60).toString().padLeft(2, '0');
  final mm = (minutes % 60).toString().padLeft(2, '0');
  return '${offset.isNegative ? '-' : '+'}$hh:$mm';
}

String describeServiceError(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      return data['message'] as String;
    }
    if (data is Map && data['error'] is String) {
      return data['error'] as String;
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'The service took too long to respond. Please try again.';
      case DioExceptionType.connectionError:
        return 'Could not reach the service. Check that it is running.';
      default:
        break;
    }
    final status = error.response?.statusCode;
    if (status != null) return 'Request failed with status $status.';
  }
  return 'Something went wrong. Please try again.';
}
