import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';

/// What the wallet service found when it checked a pending deposit or withdrawal with its payment service.
class ReconcileOutcome {
  const ReconcileOutcome({
    required this.status,
    required this.message,
    this.changed = false,
    this.actionUrl,
    this.canCancel = false,
  });

  /// SUCCESS, FAILED or PENDING.
  final String status;
  final String message;

  /// True when this check settled the record, so the lists and balance should be reloaded.
  final bool changed;

  /// Where the person can finish an unfinished payment, such as the PayPal approval page.
  final String? actionUrl;

  /// True when the person may close the deposit themselves.
  final bool canCancel;

  bool get settled => status == 'SUCCESS' || status == 'FAILED';
}

String? _toStringOrNull(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

class WalletState {
  const WalletState({
    this.loading = true,
    this.busy = false,
    this.historyLoading = false,
    this.missingWallet = false,
    this.wallet,
    this.error,
    this.deposits = const [],
    this.transfers = const [],
    this.transactions = const [],
    this.withdrawals = const [],
    this.withdrawalsLoaded = false,
  });

  final bool loading;
  final bool busy;
  final bool historyLoading;
  final bool missingWallet;
  final WalletInfo? wallet;
  final String? error;
  final List<DepositRecord> deposits;
  final List<TransferRecord> transfers;
  final List<TransactionItem> transactions;
  final List<DisbursementRecord> withdrawals;

  /// True once the withdrawal list was read, so the generic ledger rows for withdrawals can be left out as duplicates.
  final bool withdrawalsLoaded;

  WalletState copyWith({
    bool? loading,
    bool? busy,
    bool? historyLoading,
    bool? missingWallet,
    WalletInfo? wallet,
    String? error,
    bool clearError = false,
    List<DepositRecord>? deposits,
    List<TransferRecord>? transfers,
    List<TransactionItem>? transactions,
    List<DisbursementRecord>? withdrawals,
    bool? withdrawalsLoaded,
  }) {
    return WalletState(
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      historyLoading: historyLoading ?? this.historyLoading,
      missingWallet: missingWallet ?? this.missingWallet,
      wallet: wallet ?? this.wallet,
      error: clearError ? null : (error ?? this.error),
      deposits: deposits ?? this.deposits,
      transfers: transfers ?? this.transfers,
      transactions: transactions ?? this.transactions,
      withdrawals: withdrawals ?? this.withdrawals,
      withdrawalsLoaded: withdrawalsLoaded ?? this.withdrawalsLoaded,
    );
  }
}

class WalletNotifier extends StateNotifier<WalletState> {
  WalletNotifier(this._dio) : super(const WalletState()) {
    load();
  }

  final Dio _dio;

  dynamic _payload(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body.containsKey('data')) return body['data'];
    return body;
  }

  List<Map<String, dynamic>> _list(Response<dynamic> response) {
    final data = _payload(response);
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  bool _isMissingWallet(Object error) {
    if (error is DioException) {
      if (error.response?.statusCode == 404) return true;
    }
    return false;
  }

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final response = await _dio.get('/wallet');
      final data = _payload(response);
      if (data is Map) {
        state = state.copyWith(
          loading: false,
          missingWallet: false,
          wallet: WalletInfo.fromJson(Map<String, dynamic>.from(data)),
        );
        unawaited(loadHistory());
      } else {
        state = state.copyWith(loading: false, missingWallet: true);
      }
    } catch (error) {
      if (!mounted) return;
      if (_isMissingWallet(error)) {
        state = state.copyWith(loading: false, missingWallet: true);
      } else {
        state = state.copyWith(
          loading: false,
          error: describeServiceError(error),
        );
      }
    }
  }

  Future<void> refreshBalance() async {
    try {
      final response = await _dio.get('/wallet');
      final data = _payload(response);
      if (data is Map && mounted) {
        state = state.copyWith(
          wallet: WalletInfo.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    } catch (_) {}
  }

  Future<void> loadHistory() async {
    if (!mounted) return;
    state = state.copyWith(historyLoading: true);
    try {
      final results = await Future.wait<Response<dynamic>>([
        _dio.get('/deposits/history'),
        _dio.get('/wallet/transfer/history'),
        _dio.get('/transactions/history'),
      ]);
      // Withdrawals are read on their own, so a problem there never hides the rest of the activity.
      Response<dynamic>? withdrawals;
      try {
        withdrawals = await _dio.get('/disbursements/history');
      } catch (_) {
        withdrawals = null;
      }
      if (!mounted) return;
      state = state.copyWith(
        historyLoading: false,
        deposits: _list(results[0]).map(DepositRecord.fromJson).toList(),
        transfers: _list(results[1]).map(TransferRecord.fromJson).toList(),
        transactions: _list(results[2]).map(TransactionItem.fromJson).toList(),
        withdrawals: withdrawals == null ? null : _list(withdrawals).map(DisbursementRecord.fromJson).toList(),
        withdrawalsLoaded: withdrawals != null,
      );
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        historyLoading: false,
        error: describeServiceError(error),
      );
    }
  }

  Future<String?> createWallet() async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _dio.post('/wallet/create');
      if (!mounted) return null;
      state = state.copyWith(busy: false);
      await load();
      return null;
    } catch (error) {
      final message = describeServiceError(error);
      if (mounted) state = state.copyWith(busy: false, error: message);
      return message;
    }
  }

  Future<PaymentResult> deposit(DepositDraft draft) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final response = await _dio.post('/wallet/deposit', data: draft.toJson());
      final data = _payload(response);
      final result = data is Map
          ? PaymentResult.fromJson(Map<String, dynamic>.from(data))
          : const PaymentResult(
              success: false,
              reference: null,
              message: 'The wallet service sent an unexpected reply.',
            );
      if (mounted) state = state.copyWith(busy: false);
      unawaited(loadHistory());
      return result;
    } catch (error) {
      if (mounted) state = state.copyWith(busy: false);
      return PaymentResult(
        success: false,
        reference: null,
        message: describeServiceError(error),
      );
    }
  }

  Future<PaymentResult> _confirm(String path, Map<String, String> body) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final response = await _dio.post(path, data: body);
      final data = _payload(response);
      final result = data is Map
          ? PaymentResult.fromJson(Map<String, dynamic>.from(data))
          : const PaymentResult(
              success: false,
              reference: null,
              message: 'The wallet service sent an unexpected reply.',
            );
      if (mounted) state = state.copyWith(busy: false);
      await refreshBalance();
      unawaited(loadHistory());
      return result;
    } catch (error) {
      if (mounted) state = state.copyWith(busy: false);
      return PaymentResult(
        success: false,
        reference: null,
        message: describeServiceError(error),
      );
    }
  }

  /// Saves the default currency. Returns null on success or the message to show.
  Future<String?> setPreferredCurrency(String code) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final response = await _dio.put('/wallet/preferred-currency', data: {'currency': code});
      final data = _payload(response);
      if (!mounted) return null;
      state = state.copyWith(
        busy: false,
        wallet: data is Map ? WalletInfo.fromJson(Map<String, dynamic>.from(data)) : null,
      );
      return null;
    } catch (error) {
      final message = describeServiceError(error);
      if (mounted) state = state.copyWith(busy: false);
      return message;
    }
  }

  /// Saves a payout destination (M-Pesa number, Pochi number or PayPal email) so the withdrawal can use it.
  Future<String?> savePayoutDestination(String path, String field, String value) async {
    try {
      final response = await _dio.put(path, data: {field: value});
      final data = _payload(response);
      if (mounted && data is Map) {
        state = state.copyWith(wallet: WalletInfo.fromJson(Map<String, dynamic>.from(data)));
      }
      return null;
    } catch (error) {
      return describeServiceError(error);
    }
  }

  /// Removes a saved payout number (M-Pesa or Pochi). Returns an error message, or null when it was removed.
  Future<String?> removePayoutDestination(String path) async {
    try {
      final response = await _dio.delete(path);
      final data = _payload(response);
      if (mounted && data is Map) {
        state = state.copyWith(wallet: WalletInfo.fromJson(Map<String, dynamic>.from(data)));
      } else {
        await refreshBalance();
      }
      return null;
    } catch (error) {
      return describeServiceError(error);
    }
  }

  /// Checks a pending deposit or withdrawal with its payment service. The wallet service settles it when the service
  /// gives a clear answer, and reports why when it cannot. [kind] is deposit or withdrawal.
  Future<ReconcileOutcome> reconcile(String kind, String id) async {
    try {
      final response = await _dio.post('/wallet/reconcile/$kind/$id');
      final data = _payload(response);
      final map = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
      return _afterCheck(_outcomeFrom(map));
    } catch (error) {
      return ReconcileOutcome(status: 'PENDING', message: describeServiceError(error));
    }
  }

  /// Closes a deposit the person started and does not want to finish. The wallet service asks the payment service first,
  /// and settles the deposit instead if the money was already paid.
  Future<ReconcileOutcome> cancelDeposit(String id) async {
    try {
      final response = await _dio.post('/wallet/reconcile/deposit/$id/cancel');
      final data = _payload(response);
      final map = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
      return _afterCheck(_outcomeFrom(map));
    } catch (error) {
      return ReconcileOutcome(status: 'PENDING', message: describeServiceError(error));
    }
  }

  ReconcileOutcome _outcomeFrom(Map<String, dynamic> map) => ReconcileOutcome(
        status: (map['status'] ?? 'PENDING').toString().toUpperCase(),
        message: (map['message'] ?? 'Checked.').toString(),
        changed: map['changed'] == true,
        actionUrl: _toStringOrNull(map['actionUrl']),
        canCancel: map['canCancel'] == true,
      );

  ReconcileOutcome _afterCheck(ReconcileOutcome outcome) {
    if (outcome.changed) {
      unawaited(loadHistory());
      unawaited(refreshBalance());
    }
    return outcome;
  }

  /// Asks for a withdrawal. [amount] is in [currency], the currency the person typed it in.
  Future<PaymentResult> withdraw({
    required String provider,
    required double amount,
    required String currency,
    String? remarks,
    Map<String, dynamic>? extra,
  }) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final pochi = provider == 'POCHI';
      final response = await _dio.post(
        pochi ? '/disbursements/b2pochi' : '/disbursements',
        data: <String, dynamic>{
          'amount': amount,
          'currency': currency,
          if (!pochi) 'provider': provider,
          if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
          if (extra != null) ...extra,
        },
      );
      final data = _payload(response);
      final map = data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{};
      final status = (map['status'] ?? '').toString().toUpperCase();
      if (mounted) state = state.copyWith(busy: false);
      await refreshBalance();
      unawaited(loadHistory());
      return PaymentResult(
        success: status != 'FAILED',
        reference: _toStringOrNull(map['disbursementId']),
        message: (map['message'] ?? 'Withdrawal requested').toString(),
      );
    } catch (error) {
      if (mounted) state = state.copyWith(busy: false);
      return PaymentResult(success: false, reference: null, message: describeServiceError(error));
    }
  }

  /// Sends the code that makes NOWPayments start a crypto payout. Returns null on success or the message to show.
  Future<String?> verifyCryptoPayout(String disbursementId, String code) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _dio.post(
        '/disbursements/nowpayments/${Uri.encodeComponent(disbursementId)}/verify',
        data: {'verificationCode': code},
      );
      if (mounted) state = state.copyWith(busy: false);
      await refreshBalance();
      unawaited(loadHistory());
      return null;
    } catch (error) {
      if (mounted) state = state.copyWith(busy: false);
      return describeServiceError(error);
    }
  }

  Future<PaymentResult> confirmPaypal(String orderId) =>
      _confirm('/wallet/deposit/paypal/confirm', {'orderId': orderId});

  Future<PaymentResult> confirmStripe(String paymentIntentId) => _confirm(
        '/wallet/deposit/stripe/confirm',
        {'paymentIntentId': paymentIntentId},
      );

  Future<PaymentResult> confirmFlutterwave(String txRef) =>
      _confirm('/wallet/deposit/flutterwave/confirm', {'txRef': txRef});

  Future<PaymentResult> transfer({
    required String recipientEmail,
    required double amount,
    String? description,
  }) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final response = await _dio.post('/wallet/transfer', data: {
        'recipientAccountNumber': recipientEmail,
        'amount': amount,
        if (description != null && description.isNotEmpty)
          'description': description,
      });
      final data = _payload(response);
      final result = data is Map
          ? PaymentResult.fromJson(Map<String, dynamic>.from(data))
          : const PaymentResult(
              success: true,
              reference: null,
              message: 'Transfer complete',
            );
      if (mounted) state = state.copyWith(busy: false);
      await refreshBalance();
      unawaited(loadHistory());
      return result;
    } catch (error) {
      if (mounted) state = state.copyWith(busy: false);
      return PaymentResult(
        success: false,
        reference: null,
        message: describeServiceError(error),
      );
    }
  }

  Future<DepositRecord?> watchDeposit(
    String? reference, {
    Duration timeout = const Duration(seconds: 150),
    Duration interval = const Duration(seconds: 4),
  }) async {
    if (reference == null || reference.isEmpty) return null;
    final deadline = DateTime.now().add(timeout);
    while (mounted && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(interval);
      if (!mounted) return null;
      try {
        final response = await _dio.get('/deposits/history');
        final records = _list(response).map(DepositRecord.fromJson).toList();
        for (final record in records) {
          final matches =
              record.providerReference == reference || record.reference == reference;
          if (matches && !record.isPending) {
            state = state.copyWith(deposits: records);
            await refreshBalance();
            return record;
          }
        }
      } catch (_) {}
    }
    return null;
  }

  Future<DepositRecord?> latestPending(DepositProvider provider) async {
    await loadHistory();
    for (final record in state.deposits) {
      if (record.provider.toUpperCase() == provider.apiName && record.isPending) {
        return record;
      }
    }
    return null;
  }

  String stripeCheckoutUrl(String clientSecret) {
    final encoded = Uri.encodeQueryComponent(clientSecret);
    return '${AppConfig.walletUrl}/pay/stripe.html#cs=$encoded';
  }
}

final walletProvider =
    StateNotifierProvider.autoDispose<WalletNotifier, WalletState>((ref) {
  return WalletNotifier(ref.watch(walletDioProvider));
});
