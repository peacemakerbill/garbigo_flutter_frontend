import 'package:flutter/foundation.dart';

class AppConfig {
  static const String baseUrl = String.fromEnvironment(
    'AUTH_URL',
    defaultValue: 'http://localhost:8080',
  );
  static const String collectionUrl = String.fromEnvironment(
    'COLLECTION_URL',
    defaultValue: 'http://localhost:8081',
  );
  static const String walletUrl = String.fromEnvironment(
    'WALLET_URL',
    defaultValue: 'http://localhost:8084',
  );
  static const String c2bUrl = String.fromEnvironment(
    'C2B_URL',
    defaultValue: 'http://localhost:8090',
  );

  static const String messengerUrl = String.fromEnvironment(
    'MESSENGER_URL',
    defaultValue: 'http://localhost:8082',
  );

  /// Garbigo AI, the assistant service.
  static const String aiUrl = String.fromEnvironment(
    'AI_URL',
    defaultValue: 'http://localhost:8085',
  );

  /// Google Maps keys, one per platform, passed with --dart-define or a config/env file. Restrict each key to its
  /// platform in Google Cloud. Leave them empty and the app draws OpenStreetMap instead.
  static const String googleMapsAndroidKey = String.fromEnvironment('GOOGLE_MAPS_ANDROID_KEY');
  static const String googleMapsIosKey = String.fromEnvironment('GOOGLE_MAPS_IOS_KEY');
  static const String googleMapsWebKey = String.fromEnvironment('GOOGLE_MAPS_WEB_KEY');

  static const String authBase = '$baseUrl/auth';
  static const String usersBase = '$baseUrl/users';
  static const String socialBase = '$baseUrl/social';

  static const String collectionBase = '$collectionUrl/api/v1';
  static const String walletBase = walletUrl;
  static const String c2bBase = '$c2bUrl/api/v1/c2b/hakikisha';

  static const String messengerBase = messengerUrl;
  static const String aiBase = aiUrl;

  /// The STOMP endpoint of the messenger service, a plain WebSocket.
  static String get messengerWsUrl {
    final uri = Uri.parse(messengerUrl);
    final scheme = uri.scheme == 'https' ? 'wss' : 'ws';
    return uri.replace(scheme: scheme, path: '/ws-messenger').toString();
  }

  /// The key for the platform the app is running on, or an empty string.
  static String get googleMapsKey {
    if (kIsWeb) return googleMapsWebKey;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return googleMapsAndroidKey;
      case TargetPlatform.iOS:
        return googleMapsIosKey;
      default:
        return '';
    }
  }

  /// Google Maps draws on Android, iOS and the web. Desktop uses OpenStreetMap.
  static bool get googleMapsSupported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  static bool get useGoogleMap => googleMapsSupported && googleMapsKey.isNotEmpty;

  static const Duration connectTimeout = Duration(seconds: 12);
  static const Duration receiveTimeout = Duration(seconds: 20);
}
