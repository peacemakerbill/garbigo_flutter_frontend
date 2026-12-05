import 'dart:io' show InternetAddress, ServerSocket, SocketException;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

/// Which provider the person chose.
enum SocialProvider { google, facebook, github }

/// A problem with a message that can be shown to the person as it is.
class SocialAuthException implements Exception {
  const SocialAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The browser did not bring the person back to the app in time. The caller can offer the paste step instead.
class SocialCaptureTimeout implements Exception {
  const SocialCaptureTimeout();
}

/// Everything needed to send the person to a provider and read the answer.
class SocialPlan {
  const SocialPlan({
    required this.provider,
    required this.authorizeUri,
    required this.state,
    required this.captureBase,
    required this.redirectForServer,
    required this.automatic,
  });

  final SocialProvider provider;

  /// The provider page to open.
  final Uri authorizeUri;

  /// A random value the provider must send back unchanged, so a stray link cannot sign someone in.
  final String state;

  /// The address the app listens on. Linux and Windows run a small listener on its port.
  final Uri captureBase;

  /// The redirect address the auth service must be given with the code. Null for GitHub, which does not need it.
  final String? redirectForServer;

  /// True when the app can catch the answer by itself. False means the person pastes it, as a last resort.
  final bool automatic;

  String get label {
    switch (provider) {
      case SocialProvider.google:
        return 'Google';
      case SocialProvider.facebook:
        return 'Facebook';
      case SocialProvider.github:
        return 'GitHub';
    }
  }
}

/// Google, Facebook and GitHub sign in through the browser, the way Premisave does it.
///
/// On Linux and Windows the provider opens in the browser, approves Garbigo, and sends the person back to a small
/// listener the app runs on `http://localhost:3000`. The app reads the one time code from that visit, so nothing is
/// copied by hand. The auth service trades the code with the provider using the secret it keeps in its own `.env`.
///
/// Phones use the Google and Facebook SDKs instead, and the web uses the same flow when `*_REDIRECT_URI` points at
/// `/auth.html` on the same address as the app. Where none of that applies, the person is asked to paste the address
/// they land on.
///
/// The ids below are public. Put them in a `config/env/*.local.json` file. Secrets stay on the auth service.
class SocialAuthService {
  SocialAuthService._();

  static const String _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
  static const String _googleRedirect = String.fromEnvironment('GOOGLE_REDIRECT_URI');
  static const String _facebookAppId = String.fromEnvironment('FACEBOOK_APP_ID');
  static const String _facebookRedirect = String.fromEnvironment('FACEBOOK_REDIRECT_URI');
  static const String _githubClientId = String.fromEnvironment('GITHUB_CLIENT_ID');
  static const String _githubRedirect = String.fromEnvironment('GITHUB_REDIRECT_URI');

  /// Where the listener runs when a setting does not say otherwise.
  static const String _defaultRedirect = 'http://localhost:3000';

  static bool get _desktopListener =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.linux || defaultTargetPlatform == TargetPlatform.windows);

  /// Android and iOS, where Google and Facebook have their own sign in.
  static bool get usesPhoneSdk =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  static String _redirectSetting(SocialProvider provider) {
    switch (provider) {
      case SocialProvider.google:
        return _googleRedirect.trim();
      case SocialProvider.facebook:
        return _facebookRedirect.trim();
      case SocialProvider.github:
        return _githubRedirect.trim();
    }
  }

  static String _idFor(SocialProvider provider) {
    switch (provider) {
      case SocialProvider.google:
        return _googleClientId.trim();
      case SocialProvider.facebook:
        return _facebookAppId.trim();
      case SocialProvider.github:
        return _githubClientId.trim();
    }
  }

  /// Why [provider] cannot be used in this build, in words that say what to add, or null when it can.
  static String? unavailableReason(SocialProvider provider) {
    if (_idFor(provider).isNotEmpty) return null;
    switch (provider) {
      case SocialProvider.google:
        return 'Google sign in is not set up for this build. Add GOOGLE_CLIENT_ID to config/env/development.local.json '
            'and start the app with that file.';
      case SocialProvider.facebook:
        return 'Facebook sign in is not set up for this build. Add FACEBOOK_APP_ID to config/env/development.local.json '
            'and start the app with that file.';
      case SocialProvider.github:
        return 'GitHub sign in is not set up for this build. Add GITHUB_CLIENT_ID to config/env/development.local.json '
            'and start the app with that file.';
    }
  }

  /// Builds the provider address to open and decides whether the answer can be caught automatically.
  static SocialPlan plan(SocialProvider provider) {
    final setting = _redirectSetting(provider);
    final state = _randomState();
    final id = _idFor(provider);

    // GitHub works without a redirect in the request, it then uses the callback saved on the OAuth app.
    var redirectText = setting.isNotEmpty
        ? setting
        : (provider == SocialProvider.github ? '' : _defaultRedirect);
    // Facebook reads a bare address such as http://localhost:3000 as http://localhost:3000/ and then wants the code
    // traded with that exact spelling. Writing the slash ourselves keeps the dialog and the trade identical.
    if (provider == SocialProvider.facebook && redirectText.isNotEmpty) {
      final parsed = Uri.tryParse(redirectText);
      if (parsed != null && parsed.path.isEmpty && !parsed.hasQuery && !parsed.hasFragment) {
        redirectText = '$redirectText/';
      }
    }
    final captureBase = Uri.parse(redirectText.isNotEmpty ? redirectText : _defaultRedirect);

    final onWebPage = kIsWeb && captureBase.path.endsWith('auth.html');
    final automatic = _desktopListener || onWebPage;

    final Uri authorize;
    switch (provider) {
      case SocialProvider.google:
        authorize = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', <String, String>{
          'client_id': id,
          'redirect_uri': redirectText,
          'response_type': 'code',
          'scope': 'openid email profile',
          'state': state,
          'prompt': 'select_account',
        });
        break;
      case SocialProvider.facebook:
        // No version in the path: Facebook then uses the app's own default version, the same one the auth service uses when
        // it trades the code, so an expired fixed version cannot make the two disagree.
        authorize = Uri.https('www.facebook.com', '/dialog/oauth', <String, String>{
          'client_id': id,
          'redirect_uri': redirectText,
          'response_type': 'code',
          'scope': 'email,public_profile',
          'state': state,
        });
        break;
      case SocialProvider.github:
        authorize = Uri.https('github.com', '/login/oauth/authorize', <String, String>{
          'client_id': id,
          'scope': 'read:user user:email',
          'state': state,
          'allow_signup': 'true',
          if (redirectText.isNotEmpty) 'redirect_uri': redirectText,
        });
        break;
    }

    return SocialPlan(
      provider: provider,
      authorizeUri: authorize,
      state: state,
      captureBase: captureBase,
      redirectForServer: provider == SocialProvider.github ? null : redirectText,
      automatic: automatic,
    );
  }

  /// Opens the provider and waits for it to send the person back with a code. Returns null when the person closed the
  /// page or said no. Throws [SocialAuthException] with a plain message when something went wrong, and
  /// [SocialCaptureTimeout] when nobody came back in three minutes.
  static Future<String?> capture(SocialPlan plan) async {
    try {
      await _ensurePortFree(plan.captureBase);
      final result = await FlutterWebAuth2.authenticate(
        url: plan.authorizeUri.toString(),
        callbackUrlScheme: _callbackScheme(plan.captureBase),
        options: const FlutterWebAuth2Options(useWebview: false),
      ).timeout(const Duration(minutes: 3), onTimeout: () => throw const SocialCaptureTimeout());

      final back = Uri.parse(result);
      final error = back.queryParameters['error'];
      if (error != null) {
        if (error == 'access_denied') return null;
        throw SocialAuthException(back.queryParameters['error_description'] ?? '${plan.label} sign in did not complete.');
      }
      if (back.queryParameters['state'] != plan.state) {
        throw SocialAuthException('${plan.label} sign in could not be verified. Please try again.');
      }
      final code = back.queryParameters['code'];
      if (code == null || code.isEmpty) {
        throw SocialAuthException('${plan.label} did not send back a code. Please try again.');
      }
      return code;
    } on SocialAuthException {
      rethrow;
    } on SocialCaptureTimeout {
      rethrow;
    } on PlatformException catch (e) {
      if (_cancelled(e.code) || _cancelled(e.message)) return null;
      throw SocialAuthException('${plan.label} sign in could not start: ${_short(e)}');
    } catch (e) {
      if (_cancelled(e.toString())) return null;
      throw SocialAuthException('${plan.label} sign in could not start: ${_short(e)}');
    }
  }

  /// Linux and Windows catch the answer on a local port. When another program already holds it, usually the web
  /// version of this same app, say so instead of showing a socket error.
  static Future<void> _ensurePortFree(Uri base) async {
    if (!_desktopListener) return;
    try {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, base.port);
      await probe.close();
    } on SocketException {
      throw SocialAuthException(
        'Port ${base.port} is already in use by another program, most likely the web version of Garbigo still '
        'running. Close it and try again.',
      );
    }
  }

  static String _callbackScheme(Uri base) {
    if (kIsWeb) return base.scheme;
    return '${base.scheme}://${base.host}:${base.port}';
  }

  static bool _cancelled(String? text) => text != null && text.toUpperCase().contains('CANCEL');

  static String _randomState() {
    final random = Random.secure();
    return List<String>.generate(24, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  static String _short(Object e) {
    final text = e.toString();
    return text.length > 120 ? '${text.substring(0, 120)}...' : text;
  }
}
