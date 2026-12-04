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
