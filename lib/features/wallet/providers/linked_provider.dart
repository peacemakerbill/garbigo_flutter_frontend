import 'package:dio/dio.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/wallet/models/linked_models.dart';

/// A link to open in the browser and the reference to confirm with afterwards, or the reason it could not start.
class LinkStart {
  const LinkStart({this.reference, this.url, this.error});

  final String? reference;
  final String? url;
  final String? error;

  bool get ok => error == null && url != null;
}

/// Where an open Stripe card page stands: waiting, saved, expired, or an error message.
class CardCheck {
  const CardCheck(this.status, {this.error});

  final String status;
  final String? error;

  bool get saved => status == 'saved';
  bool get expired => status == 'expired';
}

/// Talks to the wallet service about the payment services a person has linked. Every action returns null on success or
/// the message to show, so the screen never has to read an error itself.
class LinkedNotifier extends StateNotifier<LinkedState> {
  LinkedNotifier(this._dio) : super(const LinkedState()) {
    load();
  }

  final Dio _dio;

  dynamic _payload(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body.containsKey('data')) return body['data'];
    return body;
  }

  Map<String, dynamic>? _map(Response<dynamic>? response) {
    if (response == null) return null;
    final data = _payload(response);
    return data is Map ? Map<String, dynamic>.from(data) : null;
  }

  Future<Response<dynamic>?> _tryGet(String path) async {
    try {
      return await _dio.get(path);
    } catch (_) {
      return null;
    }
  }

  /// Reads the status of every linked service. One service being unreachable never hides the others.
  Future<void> load() async {
    final results = await Future.wait<Response<dynamic>?>([
      _tryGet('/wallet/paypal/account'),
      _tryGet('/wallet/stripe/cards'),
      _tryGet('/wallet/stripe/connect/account'),
      _tryGet('/wallet/flutterwave/account'),
      _tryGet('/wallet/stripe/card-setup/mode'),
    ]);
    if (!mounted) return;

    final paypal = _map(results[0]);
    final bank = _map(results[2]);
    final flutterwave = _map(results[3]);
    final cardData = results[1] == null ? null : _payload(results[1]!);
    final mode = _map(results[4]);

    state = state.copyWith(
      loading: false,
      cardMode: mode == null ? const CardMode() : CardMode.fromJson(mode),
      paypal: paypal == null ? null : PaypalLink.fromJson(paypal),
      bank: bank == null ? null : StripeBankLink.fromJson(bank),
      flutterwave: flutterwave == null ? null : FlutterwaveLink.fromJson(flutterwave),
      cards: cardData is List
          ? cardData.whereType<Map>().map((c) => LinkedCard.fromJson(Map<String, dynamic>.from(c))).toList()
          : null,
    );
  }

  Future<T> _run<T>(String key, Future<T> Function() action, T Function(Object error) onError) async {
    if (mounted) state = state.copyWith(busy: key);
    try {
      return await action();
    } catch (error) {
      return onError(describeServiceError(error));
    } finally {
      if (mounted) state = state.copyWith(clearBusy: true);
    }
  }

  Future<String?> _simple(String key, Future<Response<dynamic>> Function() call) {
    return _run<String?>(key, () async {
      await call();
      await load();
      return null;
    }, (error) => error.toString());
  }

  // PayPal

  Future<LinkStart> startPaypal() {
    return _run<LinkStart>('paypal', () async {
      final data = _map(await _dio.post('/wallet/paypal/link'));
      final url = data?['approveUrl']?.toString();
      final id = data?['setupTokenId']?.toString();
      if (url == null || id == null) return const LinkStart(error: 'PayPal did not send back a page to approve on.');
      return LinkStart(reference: id, url: url);
    }, (error) => LinkStart(error: error.toString()));
  }

  Future<String?> confirmPaypal(String setupTokenId) =>
      _simple('paypal', () => _dio.post('/wallet/paypal/link/confirm', data: {'setupTokenId': setupTokenId}));

  Future<String?> disconnectPaypal() => _simple('paypal', () => _dio.put('/wallet/paypal/disconnect'));

  // Stripe cards

  /// Opens Stripe's own card page. The card is typed there, never in this app.
  Future<LinkStart> startCard() {
    return _run<LinkStart>('card', () async {
      final data = _map(await _dio.post('/wallet/stripe/card-setup/checkout'));
      final url = data?['url']?.toString();
      final id = data?['sessionId']?.toString();
      if (url == null || id == null) return const LinkStart(error: 'Stripe did not send back its card page.');
      return LinkStart(reference: id, url: url);
    }, (error) => LinkStart(error: error.toString()));
  }

  /// Asks whether the person has finished on Stripe's page. The wallet service saves the card the moment it is there.
  /// Quiet on purpose, so a poll never flashes a spinner.
  Future<CardCheck> checkCard(String sessionId) async {
    try {
      final data = _map(await _dio.get('/wallet/stripe/card-setup/checkout/${Uri.encodeComponent(sessionId)}'));
      final status = data?['status']?.toString() ?? 'waiting';
      if (status == 'saved') await load();
      return CardCheck(status);
    } catch (error) {
      return CardCheck('error', error: describeServiceError(error));
    }
  }

  /// Sandbox only: saves one of Stripe's test cards. The wallet service refuses it in production.
  Future<String?> saveTestCard(String key) =>
      _simple('card-test-$key', () => _dio.post('/wallet/stripe/card-setup/simulate', data: {'card': key}));

  Future<String?> removeCard(String paymentMethodId) => _simple(
        'card-$paymentMethodId',
        () => _dio.delete('/wallet/stripe/cards/${Uri.encodeComponent(paymentMethodId)}'),
      );

  Future<String?> makeDefaultCard(String paymentMethodId) => _simple(
        'card-$paymentMethodId',
        () => _dio.put('/wallet/stripe/cards/${Uri.encodeComponent(paymentMethodId)}/default'),
      );

  // Stripe bank payouts

  Future<LinkStart> startBank() {
    return _run<LinkStart>('bank', () async {
      final data = _map(await _dio.post('/wallet/stripe/connect/link'));
      final url = data?['onboardingUrl']?.toString();
      if (url == null) return const LinkStart(error: 'Stripe did not send back a setup page.');
      return LinkStart(reference: data?['accountId']?.toString(), url: url);
    }, (error) => LinkStart(error: error.toString()));
  }

  Future<String?> refreshBank() => _simple('bank', () => _dio.post('/wallet/stripe/connect/refresh'));

  Future<String?> unlinkBank() => _simple('bank', () => _dio.delete('/wallet/stripe/connect/link'));

  // Flutterwave

  /// Saves the mobile money number. [reference] is only a label the wallet service stores with it, the wallet number.
  Future<String?> saveFlutterwave({required String network, required String phone, required String reference}) {
    return _simple(
      'flutterwave',
      () => _dio.post('/wallet/flutterwave/link/confirm', data: {
        'customerId': reference,
        'network': network,
        'phone': phone,
      }),
    );
  }

  Future<String?> unlinkFlutterwave() => _simple('flutterwave', () => _dio.delete('/wallet/flutterwave/link'));
}

final linkedProvider = StateNotifierProvider.autoDispose<LinkedNotifier, LinkedState>((ref) {
  return LinkedNotifier(ref.watch(walletDioProvider));
});
