import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/core/network/api_client.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/models/auth_response_model.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../location/providers/live_location_provider.dart';

/// Google's phone sign in has to be set up once, before the first use, and not again.
Future<void>? _googleSignInReady;

Future<void> _prepareGoogleSignIn() {
  const serverClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
  return _googleSignInReady ??= GoogleSignIn.instance
      .initialize(serverClientId: serverClientId.isEmpty ? null : serverClientId)
      .catchError((Object e) {
    _googleSignInReady = null;
    throw e;
  });
}

class AuthState {
  final bool isLoading;
  final String? error;
  final String? token;
  final String? role;
  final bool verified;
  final bool isRestoring;
  final bool passwordResetSuccess;
  final bool signupSuccess;

  AuthState({
    this.isLoading = false,
    this.error,
    this.token,
    this.role,
    this.verified = false,
    this.isRestoring = true,
    this.passwordResetSuccess = false,
    this.signupSuccess = false,
  });

  AuthState copyWith({
    bool? isLoading,
    String? error,
    String? token,
    String? role,
    bool? verified,
    bool? isRestoring,
    bool? passwordResetSuccess,
    bool? signupSuccess,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      token: token ?? this.token,
      role: role ?? this.role,
      verified: verified ?? this.verified,
      isRestoring: isRestoring ?? this.isRestoring,
      passwordResetSuccess: passwordResetSuccess ?? this.passwordResetSuccess,
      signupSuccess: signupSuccess ?? this.signupSuccess,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this.ref) : super(AuthState()) {
    _restoreSession();
  }

  final Ref ref;

  // ==================== SESSION RESTORE ====================
  Future<void> _restoreSession() async {
    final storage = ref.read(secureStorageProvider);

    try {
      final token = await storage.read(key: 'auth_token');
      final role = await storage.read(key: 'auth_role');

      if (token != null && token.isNotEmpty) {
        state = state.copyWith(
          token: token,
          role: role,
          verified: true, // Assume verified if token exists
          isRestoring: false,
        );

        // Fetch current user data
        await ref.read(userProvider.notifier).fetchCurrentUser();
      } else {
        state = state.copyWith(isRestoring: false);
      }
    } catch (e) {
      debugPrint('Session restore error: $e');
      state = state.copyWith(isRestoring: false);
    }
  }

  Future<void> _saveToken(String token, String role) async {
    final storage = ref.read(secureStorageProvider);
    await storage.write(key: 'auth_token', value: token);
    await storage.write(key: 'auth_role', value: role);
  }

  Future<void> _clearToken() async {
    final storage = ref.read(secureStorageProvider);
    await storage.deleteAll();
  }

  // ==================== EMAIL AUTH ====================
  Future<void> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      final response = await dio.post('/signin', data: {
        'email': email,
        'password': password,
      });

      final auth = AuthResponseModel.fromJson(response.data);
      await _saveToken(auth.token, auth.role);

      state = state.copyWith(
        token: auth.token,
        role: auth.role,
        verified: auth.verified,
        isLoading: false,
      );

      if (auth.user != null) {
        ref.read(userProvider.notifier).setCurrentUser(auth.user!);
      } else {
        ref.read(userProvider.notifier).fetchCurrentUser();
      }
    } catch (e) {
      String errorMessage = 'Login failed';
      if (e is DioException) {
        final responseData = e.response?.data;
        if (responseData is Map) {
          errorMessage = responseData['message'] ?? responseData['error'] ?? 'Invalid credentials';
        } else if (responseData is String) {
          errorMessage = responseData;
        }
      }
      state = state.copyWith(isLoading: false, error: errorMessage);
      Helpers.showToast(errorMessage, isError: true);
    }
  }

  Future<void> signup(Map<String, dynamic> data) async {
    state = state.copyWith(isLoading: true, error: null, signupSuccess: false);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      await dio.post('/signup', data: data);

      state = AuthState(
        isRestoring: false,
        signupSuccess: true,
      );

      Helpers.showToast('Signup successful! Please check your email to verify.');
    } catch (e) {
      String errorMessage = 'Signup failed';
      if (e is DioException) {
        final responseData = e.response?.data;
        if (responseData is Map) {
          errorMessage = responseData['message'] ?? responseData['error'] ?? 'Please check your information';
        } else if (responseData is String) {
          errorMessage = responseData;
        }
      }
      state = state.copyWith(isLoading: false, error: errorMessage);
      Helpers.showToast(errorMessage, isError: true);
    }
  }

  /// Drops a message left over from another screen, so a form opens clean.
  void clearError() {
    if (state.error != null) state = state.copyWith(error: null);
  }

  // ==================== PASSWORD MANAGEMENT ====================
  /// A message a person can act on: the one the auth service wrote when it sent one, otherwise a plain sentence for
  /// the kind of failure (no connection, too many tries, a fault on the server).
  String _apiMessage(Object error, String fallback) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final text = (data['message'] ?? data['error'])?.toString().trim() ?? '';
        if (text.isNotEmpty) return text;
      }
      if (data is String && data.trim().isNotEmpty && data.length < 300 && !data.trimLeft().startsWith('<')) {
        return data.trim();
      }
      final code = error.response?.statusCode ?? 0;
      if (error.response == null) {
        return 'We could not reach Garbigo. Please check your internet connection and try again.';
      }
      if (code == 429) return 'Too many tries. Please wait a minute and try again.';
      if (code >= 500) return 'Something went wrong on our side. Please try again in a few minutes.';
    }
    return fallback;
  }

  /// Asks for a reset link. Returns true when the email was sent, so the screen can go to sign in. On false the reason
  /// is in [AuthState.error] in words the person can act on.
  Future<bool> forgotPassword(String email) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      await dio.post('/reset-password/request', data: {'email': email});
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _apiMessage(e, 'We could not send the reset link. Please try again in a few minutes.'),
      );
      return false;
    }
  }

  Future<void> resetPassword(String token, String newPassword) async {
    state = state.copyWith(
      isLoading: true,
      error: null,
      passwordResetSuccess: false,
    );

    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      await dio.post(
        '/reset-password/confirm?token=$token',
        data: {'newPassword': newPassword},
      );

      state = state.copyWith(
        isLoading: false,
        passwordResetSuccess: true,
        error: null,
      );

      Helpers.showToast('Password reset successful! Redirecting to login...');
    } catch (e) {
      String errorMsg = 'Password reset failed';
      if (e is DioException) {
        final responseData = e.response?.data;
        if (responseData is Map) {
          errorMsg = responseData['message'] ?? responseData['error'] ?? 'Password reset failed';
        } else if (responseData is String) {
          errorMsg = responseData;
        }
      }

      state = state.copyWith(
        isLoading: false,
        error: errorMsg,
        passwordResetSuccess: false,
      );

      Helpers.showToast(errorMsg, isError: true);
    }
  }

  // ==================== EMAIL VERIFICATION ====================
  Future<void> verifyEmail(String token) async {
    if (token.isEmpty) {
      state = state.copyWith(isLoading: false, error: 'Invalid verification token');
      return;
    }

    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      await dio.get('/verify?token=$token');

      state = state.copyWith(
        isLoading: false,
        verified: true,
      );

      Helpers.showToast('Email verified successfully');
    } catch (e) {
      String errorMsg = 'Verification failed';
      if (e is DioException) {
        final responseData = e.response?.data;
        if (responseData is Map) {
          errorMsg = responseData['message'] ?? responseData['error'] ?? 'Verification failed';
        } else if (responseData is String) {
          errorMsg = responseData;
        }
      }
      state = state.copyWith(isLoading: false, error: errorMsg);
      Helpers.showToast(errorMsg, isError: true);
    }
  }

  /// Asks for a new verification link. Returns true when the email was sent.
  Future<bool> resendVerification(String email) async {
    if (email.isEmpty) {
      state = state.copyWith(isLoading: false, error: 'Please enter your email address.');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      await dio.post('/resend-verification', data: {'email': email});
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _apiMessage(e, 'We could not send a new link. Please try again in a few minutes.'),
      );
      return false;
    }
  }

  // ==================== SOCIAL LOGINS ====================
  /// Message from the auth service when it sent one, otherwise the fallback.
  String _socialMessage(Object error, String fallback) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) return data['message'].toString();
      if (error.response == null) return 'Could not reach the Garbigo auth service. Is it running?';
    }
    return fallback;
  }

  /// Posts a provider credential to the auth service and signs the person in with the answer.
  Future<void> _finishSocialLogin(String provider, Map<String, dynamic> body, String label) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      final response = await dio.post('/social/$provider', data: body);

      final auth = AuthResponseModel.fromJson(response.data);
      await _saveToken(auth.token, auth.role);

      state = state.copyWith(
        token: auth.token,
        role: auth.role,
        verified: auth.verified,
        isLoading: false,
      );
      ref.read(userProvider.notifier).fetchCurrentUser();
    } catch (e) {
      final message = _socialMessage(e, '$label login failed');
      state = state.copyWith(isLoading: false, error: message);
      Helpers.showToast(message, isError: true);
    }
  }

  /// Google sign in with the phone SDK (Android and iOS). Web and desktop use [googleLoginWithCode].
  Future<void> googleLogin() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _prepareGoogleSignIn();
      final GoogleSignInAccount googleUser;
      try {
        googleUser = await GoogleSignIn.instance.authenticate();
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) {
          state = state.copyWith(isLoading: false);
          return;
        }
        rethrow;
      }
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        throw Exception('Google gave no ID token. Set GOOGLE_CLIENT_ID to the Web client id.');
      }
      await _finishSocialLogin('google', {'token': idToken}, 'Google');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      Helpers.showToast('Google login failed', isError: true);
    }
  }

  /// Google sign in from the browser flow: the one time code plus the redirect address that was used.
  Future<void> googleLoginWithCode(String code, String redirectUri) =>
      _finishSocialLogin('google', {'token': code, 'redirectUri': redirectUri}, 'Google');

  /// Facebook sign in with the phone SDK (Android and iOS). Web and desktop use [facebookLoginWithCode].
  Future<void> facebookLogin() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final result = await FacebookAuth.instance.login();
      if (result.status == LoginStatus.success && result.accessToken != null) {
        await _finishSocialLogin('facebook', {'token': result.accessToken!.tokenString}, 'Facebook');
      } else {
        state = state.copyWith(isLoading: false);
        if (result.status == LoginStatus.failed) {
          Helpers.showToast(result.message ?? 'Facebook login failed', isError: true);
        }
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      Helpers.showToast('Facebook login failed', isError: true);
    }
  }

  /// Facebook sign in from the browser flow: the one time code plus the redirect address that was used.
  Future<void> facebookLoginWithCode(String code, String redirectUri) =>
      _finishSocialLogin('facebook', {'token': code, 'redirectUri': redirectUri}, 'Facebook');

  Future<void> appleLogin() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
      );

      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      final response = await dio.post('/social/apple', data: {'token': credential.identityToken});

      final auth = AuthResponseModel.fromJson(response.data);
      await _saveToken(auth.token, auth.role);

      state = state.copyWith(
        token: auth.token,
        role: auth.role,
        verified: auth.verified,
        isLoading: false,
      );
      ref.read(userProvider.notifier).fetchCurrentUser();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      Helpers.showToast('Apple login failed', isError: true);
    }
  }

  /// Signs in with the code GitHub returned after the person approved the app.
  Future<void> githubLoginWithCode(String code) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.authBase));
      final response = await dio.post('/social/github', data: {'token': code});

      final auth = AuthResponseModel.fromJson(response.data);
      await _saveToken(auth.token, auth.role);

      state = state.copyWith(
        token: auth.token,
        role: auth.role,
        verified: auth.verified,
        isLoading: false,
      );
      ref.read(userProvider.notifier).fetchCurrentUser();
    } catch (e) {
      var message = 'GitHub login failed';
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map && data['message'] != null) {
          message = data['message'].toString();
        }
      }
      state = state.copyWith(isLoading: false, error: message);
      Helpers.showToast(message, isError: true);
    }
  }

  // ==================== LOGOUT ====================
  Future<void> logout() async {
    await _clearToken();

    state = AuthState(isRestoring: false);
    ref.read(userProvider.notifier).clear();
    ref.read(liveLocationProvider.notifier).stopTracking();

    Helpers.showToast('Logged out successfully');
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
      (ref) => AuthNotifier(ref),
);