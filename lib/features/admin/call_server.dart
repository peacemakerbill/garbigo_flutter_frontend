import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/calls/call_json.dart';

// The LiveKit media server that carries calls. Administrators only. The messenger starts and repairs it by itself; this is
// where an administrator sees what it found and can ask for a start or a repair.

class CallServerStatus {
  const CallServerStatus({
    this.state = 'DOWN',
    this.ok = false,
    this.message = '',
    this.managed = true,
    this.url = '',
    this.checkedAt,
    this.lastAction = '',
  });

  /// HEALTHY, STARTING, DOWN, KEY_MISMATCH, DOCKER_UNAVAILABLE, NOT_CONFIGURED or UNMANAGED.
  final String state;
  final bool ok;
  final String message;

  /// True when the messenger starts and repairs the server itself.
  final bool managed;
  final String url;
  final DateTime? checkedAt;
  final String lastAction;

  factory CallServerStatus.fromJson(Map<String, dynamic> j) => CallServerStatus(
        state: strOr(j['state'], 'DOWN'),
        ok: boolOr(j['ok']),
        message: strOr(j['message']),
        managed: boolOr(j['managed'], true),
        url: strOr(j['url']),
        checkedAt: DateTime.tryParse(strOr(j['checkedAt']))?.toLocal(),
        lastAction: strOr(j['lastAction']),
      );
}

class CallServerRepository {
  CallServerRepository(this._dio);

  final Dio _dio;

  static const String _base = '/api/call-server';

  Future<CallServerStatus> status() async => CallServerStatus.fromJson(asMap((await _dio.get(_base)).data));

  /// Starts the server when it is down. Can take up to half a minute while it comes up.
  Future<CallServerStatus> start() async => CallServerStatus.fromJson(asMap((await _dio.post('$_base/start',
          options: Options(receiveTimeout: const Duration(minutes: 5), sendTimeout: const Duration(minutes: 1))))
      .data));

  /// Recreates the containers so they pick up the key the messenger uses.
  Future<CallServerStatus> repair() async => CallServerStatus.fromJson(asMap((await _dio.post('$_base/repair',
          options: Options(receiveTimeout: const Duration(minutes: 5), sendTimeout: const Duration(minutes: 1))))
      .data));
}

final callServerRepositoryProvider = Provider<CallServerRepository>((ref) => CallServerRepository(ref.watch(messengerDioProvider)));

final callServerProvider = FutureProvider.autoDispose<CallServerStatus>((ref) => ref.watch(callServerRepositoryProvider).status());
