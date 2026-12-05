import 'package:garbigo_frontend/features/auth/models/user_model.dart';

class AuthResponseModel {
  final String token;
  final String role;
  final bool verified;
  final UserModel? user;

  AuthResponseModel({
    required this.token,
    required this.role,
    required this.verified,
    this.user,
  });

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) {
    final token = (json['token'] ?? '').toString();
    return AuthResponseModel(
      token: token,
      role: json['role'] ?? 'CLIENT',
      // The auth service only hands a token to a verified account and no longer repeats that in the answer, so a
      // token with no flag means verified. Reading the missing flag as false kept people on the sign in page.
      verified: json['verified'] ?? token.isNotEmpty,
      user: json['user'] != null ? UserModel.fromJson(json['user']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'token': token,
      'role': role,
      'verified': verified,
      if (user != null) 'user': user!.toJson(),
    };
  }
}