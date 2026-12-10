// What the wallet knows about each payment service the person has linked.

String? _text(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

bool _flag(dynamic value) => value is bool ? value : false;

/// Mobile networks Flutterwave can pay out to or collect from.
const List<String> kFlutterwaveNetworks = ['MTN', 'VODAFONE', 'AIRTELTIGO', 'AIRTEL', 'TIGO', 'MPS'];

/// Coins NOWPayments can send and receive.
const List<String> kCryptoCoins = ['usdttrc20', 'usdtbsc', 'btc', 'eth', 'ltc'];

/// A card saved with Stripe.
class LinkedCard {
  const LinkedCard({required this.id, required this.brand, required this.last4, required this.isDefault});

  final String id;
  final String brand;
  final String last4;
  final bool isDefault;

  factory LinkedCard.fromJson(Map<String, dynamic> json) {
    return LinkedCard(
      id: (json['paymentMethodId'] ?? '').toString(),
      brand: (json['brand'] ?? 'Card').toString(),
      last4: (json['last4'] ?? '').toString(),
      isDefault: _flag(json['default'] ?? json['isDefault']),
    );
  }

  String get title {
    final name = brand.isEmpty ? 'Card' : '${brand[0].toUpperCase()}${brand.substring(1)}';
    return last4.isEmpty ? name : '$name ending $last4';
  }
}

class PaypalLink {
  const PaypalLink({this.linked = false, this.email});

  final bool linked;
  final String? email;

  factory PaypalLink.fromJson(Map<String, dynamic> json) =>
      PaypalLink(linked: _flag(json['linked']), email: _text(json['email']));
}

/// The bank account Stripe pays withdrawals into (a Stripe Connect account).
class StripeBankLink {
  const StripeBankLink({this.linked = false, this.payoutsEnabled = false, this.country, this.bankName, this.bankLast4});

  final bool linked;
  final bool payoutsEnabled;
  final String? country;
  final String? bankName;
  final String? bankLast4;

  bool get ready => linked && payoutsEnabled;

  factory StripeBankLink.fromJson(Map<String, dynamic> json) => StripeBankLink(
        linked: _flag(json['linked']),
        payoutsEnabled: _flag(json['payoutsEnabled']),
        country: _text(json['country']),
        bankName: _text(json['bankName']),
        bankLast4: _text(json['bankLast4']),
      );

  String get description {
    final name = bankName ?? 'Bank account';
    return bankLast4 == null ? name : '$name ending $bankLast4';
  }
}

/// The mobile money number saved for Flutterwave.
class FlutterwaveLink {
  const FlutterwaveLink({this.linked = false, this.network, this.phone});

  final bool linked;
  final String? network;
  final String? phone;

  factory FlutterwaveLink.fromJson(Map<String, dynamic> json) => FlutterwaveLink(
        linked: _flag(json['linked']),
        network: _text(json['network']),
        phone: _text(json['phone']),
      );
}

/// One of Stripe's test cards the wallet service offers in a sandbox.
class TestCardOption {
  const TestCardOption({required this.key, required this.label, required this.note});

  final String key;
  final String label;
  final String note;

  factory TestCardOption.fromJson(Map<String, dynamic> json) => TestCardOption(
        key: (json['key'] ?? '').toString(),
        label: (json['label'] ?? '').toString(),
        note: (json['note'] ?? '').toString(),
      );
}

/// How cards can be added on this deployment. In production [simulationAvailable] is false and there are no test cards,
/// so the app shows nothing but Stripe's own page.
class CardMode {
  const CardMode({this.environment = '', this.simulationAvailable = false, this.testCards = const []});

  final String environment;
  final bool simulationAvailable;
  final List<TestCardOption> testCards;

  factory CardMode.fromJson(Map<String, dynamic> json) {
    final raw = json['testCards'];
    final cards = raw is List
        ? raw.whereType<Map>().map((c) => TestCardOption.fromJson(Map<String, dynamic>.from(c))).toList()
        : <TestCardOption>[];
    final on = _flag(json['simulationAvailable']) && cards.isNotEmpty;
    return CardMode(
      environment: (json['environment'] ?? '').toString(),
      simulationAvailable: on,
      testCards: on ? cards : const [],
    );
  }
}

class LinkedState {
  const LinkedState({
    this.loading = true,
    this.cardMode = const CardMode(),
    this.busy,
    this.cards = const [],
    this.paypal = const PaypalLink(),
    this.bank = const StripeBankLink(),
    this.flutterwave = const FlutterwaveLink(),
  });

  final bool loading;
  final CardMode cardMode;

  /// Which action is running right now, such as 'paypal' or 'card', so only that button shows progress.
  final String? busy;
  final List<LinkedCard> cards;
  final PaypalLink paypal;
  final StripeBankLink bank;
  final FlutterwaveLink flutterwave;

  LinkedState copyWith({
    bool? loading,
    CardMode? cardMode,
    String? busy,
    bool clearBusy = false,
    List<LinkedCard>? cards,
    PaypalLink? paypal,
    StripeBankLink? bank,
    FlutterwaveLink? flutterwave,
  }) {
    return LinkedState(
      loading: loading ?? this.loading,
      cardMode: cardMode ?? this.cardMode,
      busy: clearBusy ? null : (busy ?? this.busy),
      cards: cards ?? this.cards,
      paypal: paypal ?? this.paypal,
      bank: bank ?? this.bank,
      flutterwave: flutterwave ?? this.flutterwave,
    );
  }
}
