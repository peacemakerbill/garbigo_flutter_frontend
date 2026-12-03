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

  static const String authBase = '$baseUrl/auth';
  static const String usersBase = '$baseUrl/users';
  static const String socialBase = '$baseUrl/social';

  static const String collectionBase = '$collectionUrl/api/v1';
  static const String walletBase = walletUrl;
  static const String c2bBase = '$c2bUrl/api/v1/c2b/hakikisha';

  static const Duration connectTimeout = Duration(seconds: 12);
  static const Duration receiveTimeout = Duration(seconds: 20);
}
