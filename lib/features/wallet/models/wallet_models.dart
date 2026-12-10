double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

bool _toBool(dynamic value) => value is bool ? value : false;

String? _toStringOrNull(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

DateTime? _toDate(dynamic value) {
  if (value is String) return DateTime.tryParse(value);
  if (value is List && value.length >= 3) {
    final parts = value.map((e) => e is num ? e.toInt() : 0).toList();
    return DateTime(
      parts[0],
      parts[1],
      parts[2],
      parts.length > 3 ? parts[3] : 0,
      parts.length > 4 ? parts[4] : 0,
      parts.length > 5 ? parts[5] : 0,
    );
  }
  return null;
}

String _preferred(dynamic value) {
  final code = (value ?? '').toString().trim().toUpperCase();
  return code.length == 3 ? code : 'USD';
}

class WalletInfo {
  const WalletInfo({
    required this.id,
    required this.accountNumber,
    required this.balance,
    required this.currency,
    required this.isFrozen,
    this.preferredCurrency = 'USD',
    this.mpesaPhone,
    this.pochiPhone,
    this.paypalEmail,
    this.hasSavedCard = false,
    this.cardBrand,
    this.cardLast4,
    this.hasPaypalConnected = false,
  });

  final String id;
  final String accountNumber;
  final double balance;
  final String currency;
  final bool isFrozen;

  /// The currency amount fields start in and equivalents are shown in. The balance itself is always in [currency] (USD).
  final String preferredCurrency;
  final String? mpesaPhone;
  final String? pochiPhone;
  final String? paypalEmail;
  final bool hasSavedCard;
  final String? cardBrand;
  final String? cardLast4;
  final bool hasPaypalConnected;

  factory WalletInfo.fromJson(Map<String, dynamic> json) {
    return WalletInfo(
      id: (json['id'] ?? '').toString(),
      accountNumber: (json['accountNumber'] ?? '').toString(),
      balance: _toDouble(json['balance']),
      currency: (json['currency'] ?? 'USD').toString(),
      isFrozen: _toBool(json['frozen'] ?? json['isFrozen']),
      preferredCurrency: _preferred(json['preferredCurrency']),
      mpesaPhone: _toStringOrNull(json['mpesaPhoneNumber']),
      pochiPhone: _toStringOrNull(json['pochiPhoneNumber']),
      paypalEmail: _toStringOrNull(
        json['paypalConnectedEmail'] ?? json['paypalEmail'],
      ),
      hasSavedCard: _toBool(json['hasSavedCard']),
      cardBrand: _toStringOrNull(json['cardBrand']),
      cardLast4: _toStringOrNull(json['cardLast4']),
      hasPaypalConnected: _toBool(json['hasPaypalConnected']),
    );
  }
}

class PaymentResult {
  const PaymentResult({
    required this.success,
    required this.reference,
    required this.message,
  });

  final bool success;
  final String? reference;
  final String message;

  factory PaymentResult.fromJson(Map<String, dynamic> json) {
    return PaymentResult(
      success: _toBool(json['success']),
      reference: _toStringOrNull(json['transactionId']),
      message: (json['message'] ?? '').toString(),
    );
  }
}

class DepositRecord {
  const DepositRecord({
    required this.id,
    required this.amount,
    required this.currency,
    required this.provider,
    required this.status,
    this.channel,
    this.reference,
    this.providerReference,
    this.failureReason,
    this.payAddress,
    this.payAmount,
    this.payCurrency,
    this.priceAmount,
    this.priceCurrency,
    this.createdAt,
  });

  final String id;
  final double amount;
  final String currency;
  final String provider;
  final String status;
  final String? channel;
  final String? reference;
  final String? providerReference;
  final String? failureReason;
  final String? payAddress;
  final String? payAmount;
  final String? payCurrency;
  final double? priceAmount;
  final String? priceCurrency;
  final DateTime? createdAt;

  bool get isPending => status == 'PENDING';
  bool get isSuccess => status == 'SUCCESS';
  bool get isFailed => status == 'FAILED';

  factory DepositRecord.fromJson(Map<String, dynamic> json) {
    return DepositRecord(
      id: (json['id'] ?? '').toString(),
      amount: _toDouble(json['amount']),
      currency: (json['currency'] ?? 'USD').toString(),
      provider: (json['provider'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      channel: _toStringOrNull(json['channel']),
      reference: _toStringOrNull(json['reference']),
      providerReference: _toStringOrNull(json['providerReference']),
      failureReason: _toStringOrNull(json['failureReason']),
      payAddress: _toStringOrNull(json['payAddress']),
      payAmount: _toStringOrNull(json['payAmount']),
      payCurrency: _toStringOrNull(json['payCurrency']),
      priceAmount:
          json['priceAmount'] == null ? null : _toDouble(json['priceAmount']),
      priceCurrency: _toStringOrNull(json['priceCurrency']),
      createdAt: _toDate(json['createdAt']),
    );
  }
}

/// A withdrawal: money that left the wallet for a payment service.
class DisbursementRecord {
  const DisbursementRecord({
    required this.id,
    required this.amount,
    required this.currency,
    required this.provider,
    required this.status,
    this.totalDebited,
    this.nativeAmount,
    this.nativeCurrency,
    this.destination,
    this.channel,
    this.reference,
    this.providerReference,
    this.failureReason,
    this.createdAt,
  });

  final String id;
  final double amount;
  final String currency;
  final String provider;
  final String status;

  /// What the wallet was charged, which is the amount plus the fee.
  final double? totalDebited;

  /// The figure that really went out in the payment service's own currency, such as Kenyan shillings.
  final double? nativeAmount;
  final String? nativeCurrency;
  final String? destination;
  final String? channel;
  final String? reference;
  final String? providerReference;
  final String? failureReason;
  final DateTime? createdAt;

  factory DisbursementRecord.fromJson(Map<String, dynamic> json) {
    return DisbursementRecord(
      id: (json['id'] ?? '').toString(),
      amount: _toDouble(json['amount']),
      currency: (json['currency'] ?? 'USD').toString(),
      provider: (json['provider'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      totalDebited: json['totalDebited'] == null ? null : _toDouble(json['totalDebited']),
      nativeAmount: json['nativeAmount'] == null ? null : _toDouble(json['nativeAmount']),
      nativeCurrency: _toStringOrNull(json['nativeCurrency']),
      destination: _toStringOrNull(json['destination']),
      channel: _toStringOrNull(json['channel']),
      reference: _toStringOrNull(json['reference']),
      providerReference: _toStringOrNull(json['providerReference']),
      failureReason: _toStringOrNull(json['failureReason']),
      createdAt: _toDate(json['createdAt']),
    );
  }
}

class TransferRecord {
  const TransferRecord({
    required this.id,
    required this.direction,
    required this.amount,
    required this.currency,
    required this.status,
    this.senderId,
    this.recipientId,
    this.senderEmail,
    this.recipientEmail,
    this.reference,
    this.description,
    this.failureReason,
    this.createdAt,
  });

  final String id;
  final String direction;
  final double amount;
  final String currency;
  final String status;
  final String? senderId;
  final String? recipientId;
  final String? senderEmail;
  final String? recipientEmail;
  final String? reference;
  final String? description;
  final String? failureReason;
  final DateTime? createdAt;

  bool get isSent => direction == 'SENT';

  factory TransferRecord.fromJson(Map<String, dynamic> json) {
    return TransferRecord(
      id: (json['id'] ?? '').toString(),
      direction: (json['direction'] ?? '').toString(),
      amount: _toDouble(json['amount']),
      currency: (json['currency'] ?? 'USD').toString(),
      status: (json['status'] ?? '').toString(),
      senderId: _toStringOrNull(json['senderId']),
      recipientId: _toStringOrNull(json['recipientId']),
      senderEmail: _toStringOrNull(json['senderEmail']),
      recipientEmail: _toStringOrNull(json['recipientEmail']),
      reference: _toStringOrNull(json['reference']),
      description: _toStringOrNull(json['description']),
      failureReason: _toStringOrNull(json['failureReason']),
      createdAt: _toDate(json['createdAt']),
    );
  }
}

class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.type,
    required this.status,
    required this.amount,
    required this.currency,
    this.description,
    this.createdAt,
  });

  final String id;
  final String type;
  final String status;
  final double amount;
  final String currency;
  final String? description;
  final DateTime? createdAt;

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      amount: _toDouble(json['amount']),
      currency: (json['currency'] ?? 'USD').toString(),
      description: _toStringOrNull(json['description']),
      createdAt: _toDate(json['createdAt']),
    );
  }
}

enum DepositProvider { mpesa, stripe, paypal, flutterwave, nowpayments }

extension DepositProviderInfo on DepositProvider {
  String get apiName {
    switch (this) {
      case DepositProvider.mpesa:
        return 'MPESA';
      case DepositProvider.stripe:
        return 'STRIPE';
      case DepositProvider.paypal:
        return 'PAYPAL';
      case DepositProvider.flutterwave:
        return 'FLUTTERWAVE';
      case DepositProvider.nowpayments:
        return 'NOWPAYMENTS';
    }
  }

  String get label {
    switch (this) {
      case DepositProvider.mpesa:
        return 'M-Pesa';
      case DepositProvider.stripe:
        return 'Stripe';
      case DepositProvider.paypal:
        return 'PayPal';
      case DepositProvider.flutterwave:
        return 'Flutterwave';
      case DepositProvider.nowpayments:
        return 'NOWPayments';
    }
  }

  String get hint {
    switch (this) {
      case DepositProvider.mpesa:
        return 'Enter the amount in KES, the same amount your phone will ask for. Your wallet is credited the USD equivalent.';
      case DepositProvider.stripe:
        return 'Pay by card through Stripe, charged in US dollars. Visa and Mastercard work.';
      case DepositProvider.paypal:
        return 'Approve the payment in PayPal, charged in US dollars.';
      case DepositProvider.flutterwave:
        return 'Mobile money through Flutterwave. Enter the amount in your local currency, the same amount your phone will ask for. Your wallet is credited the USD equivalent.';
      case DepositProvider.nowpayments:
        return 'Crypto through NOWPayments: USDT, BTC and other coins. The amount is priced in the currency you choose and credited in USD.';
    }
  }

  String get defaultCurrency {
    switch (this) {
      case DepositProvider.mpesa:
        return 'KES';
      case DepositProvider.stripe:
      case DepositProvider.paypal:
        return 'USD';
      case DepositProvider.flutterwave:
        return 'GHS';
      case DepositProvider.nowpayments:
        return 'USD';
    }
  }
}

class DepositDraft {
  const DepositDraft({
    required this.provider,
    required this.amount,
    this.currency,
    this.phoneNumber,
    this.customerName,
    this.customerPhone,
    this.countryCode,
    this.mobileNetwork,
    this.cryptoCurrency,
    this.priceCurrency,
    this.sandboxCase,
  });

  final DepositProvider provider;
  final double amount;
  final String? currency;
  final String? phoneNumber;
  final String? customerName;
  final String? customerPhone;
  final String? countryCode;
  final String? mobileNetwork;
  final String? cryptoCurrency;
  final String? priceCurrency;
  final String? sandboxCase;

  Map<String, dynamic> toJson() {
    final body = <String, dynamic>{
      'amount': amount,
      'provider': provider.apiName,
    };
    switch (provider) {
      case DepositProvider.mpesa:
        body['phoneNumber'] = phoneNumber;
        break;
      case DepositProvider.stripe:
        body['currency'] = 'usd';
        break;
      case DepositProvider.paypal:
        body['currency'] = 'USD';
        break;
      case DepositProvider.flutterwave:
        body['currency'] = currency;
        body['customerName'] = customerName;
        body['customerPhone'] = customerPhone;
        body['flutterwaveCountryCode'] = countryCode;
        body['flutterwaveMobileNetwork'] = mobileNetwork;
        break;
      case DepositProvider.nowpayments:
        body['currency'] = cryptoCurrency;
        body['nowPaymentsPriceCurrency'] = priceCurrency ?? 'usd';
        if (sandboxCase != null && sandboxCase!.isNotEmpty) {
          body['nowPaymentsSandboxCase'] = sandboxCase;
        }
        break;
    }
    body.removeWhere((key, value) => value == null);
    return body;
  }
}
