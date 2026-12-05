import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:image_picker/image_picker.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';

class ProfileState {
  final bool isLoading;
  final String? error;
  final String? successMessage;

  ProfileState({
    this.isLoading = false,
    this.error,
    this.successMessage,
  });

  ProfileState copyWith({
    bool? isLoading,
    String? error,
    String? successMessage,
  }) {
    return ProfileState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      successMessage: successMessage,
    );
  }
}

class ProfileNotifier extends StateNotifier<ProfileState> {
  ProfileNotifier(this.ref) : super(ProfileState());

  final Ref ref;

  /// Upload profile picture instantly when user selects image
  Future<void> updateProfilePicture(XFile imageFile) async {
    state = state.copyWith(isLoading: true, error: null, successMessage: null);

    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl));
      final token = ref.read(authProvider).token;
      if (token == null) throw Exception('Not authenticated');

      final formData = FormData();

      MultipartFile multipartFile;
      if (kIsWeb) {
        final bytes = await imageFile.readAsBytes();
        multipartFile = MultipartFile.fromBytes(bytes, filename: imageFile.name);
      } else {
        multipartFile = await MultipartFile.fromFile(imageFile.path, filename: imageFile.name);
      }

      formData.files.add(MapEntry('profilePicture', multipartFile));

      await dio.put(
        '/users/profile/picture',
        data: formData,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      await ref.read(userProvider.notifier).fetchCurrentUser();

      state = state.copyWith(
        isLoading: false,
        successMessage: 'Profile picture updated successfully',
      );
      Helpers.showToast('Profile picture updated');
    } catch (e) {
      final msg = _problem(e, 'Failed to update profile picture');
      state = state.copyWith(isLoading: false, error: msg);
      Helpers.showToast(msg, isError: true);
    }
  }

  /// Upload a cover photo, the wide picture across the top of the profile.
  Future<void> updateCoverPhoto(XFile imageFile) async {
    state = state.copyWith(isLoading: true, error: null, successMessage: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl));
      final token = ref.read(authProvider).token;
      if (token == null) throw Exception('Not authenticated');

      final MultipartFile file;
      if (kIsWeb) {
        final bytes = await imageFile.readAsBytes();
        file = MultipartFile.fromBytes(bytes, filename: imageFile.name);
      } else {
        file = await MultipartFile.fromFile(imageFile.path, filename: imageFile.name);
      }
      final formData = FormData()..files.add(MapEntry('coverPhoto', file));

      await dio.put(
        '/users/profile/cover-photo',
        data: formData,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await ref.read(userProvider.notifier).fetchCurrentUser();
      state = state.copyWith(isLoading: false, successMessage: 'Cover photo updated');
      Helpers.showToast('Cover photo updated');
    } catch (e) {
      final msg = _problem(e, 'Could not update the cover photo');
      state = state.copyWith(isLoading: false, error: msg);
      Helpers.showToast(msg, isError: true);
    }
  }

  /// Take the cover photo off again and go back to the plain cover.
  Future<void> removeCoverPhoto() async {
    state = state.copyWith(isLoading: true, error: null, successMessage: null);
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl));
      final token = ref.read(authProvider).token;
      if (token == null) throw Exception('Not authenticated');
      await dio.delete(
        '/users/profile/cover-photo',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await ref.read(userProvider.notifier).fetchCurrentUser();
      state = state.copyWith(isLoading: false, successMessage: 'Cover photo removed');
      Helpers.showToast('Cover photo removed');
    } catch (e) {
      final msg = _problem(e, 'Could not remove the cover photo');
      state = state.copyWith(isLoading: false, error: msg);
      Helpers.showToast(msg, isError: true);
    }
  }

  /// A short sentence for the person. A server can answer with JSON, with plain text or with nothing at all (a
  /// refusal from the security layer has no body), so the body is checked before it is read. Reading it blindly is
  /// what used to throw inside the catch block and leave the screen loading for ever.
  String _problem(Object e, String fallback) {
    if (e is DioException) {
      final response = e.response;
      if (response == null) {
        return 'Could not reach the server. Check your connection and try again.';
      }
      final data = response.data;
      if (data is Map) {
        final text = (data['message'] ?? data['error'])?.toString().trim() ?? '';
        if (text.isNotEmpty) return text;
      } else if (data is String) {
        final text = data.trim();
        if (text.isNotEmpty && text.length <= 200 && !text.startsWith('<')) return text;
      }
      switch (response.statusCode) {
        case 401:
          return 'Your session has ended. Please sign in again.';
        case 403:
          return 'This account is not allowed to do that.';
        case 413:
          return 'That file is too large. Please choose a smaller one.';
        case 415:
          return 'That file type is not supported. Please choose a JPG or PNG picture.';
      }
      return fallback;
    }
    return fallback;
  }

  /// Update only text fields (used by Save Changes button)
  Future<void> updateProfileData(Map<String, dynamic> data) async {
    state = state.copyWith(isLoading: true, error: null, successMessage: null);

    try {
      final dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl));
      final token = ref.read(authProvider).token;
      if (token == null) throw Exception('Not authenticated');

      final updateData = data.map((key, value) =>
          MapEntry(key, value?.toString().trim()));

      await dio.put(
        '/users/profile',
        data: updateData,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );

      await ref.read(userProvider.notifier).fetchCurrentUser();

      state = state.copyWith(
        isLoading: false,
        successMessage: 'Profile updated successfully',
      );
      Helpers.showToast('Profile updated successfully');
    } catch (e) {
      final msg = _problem(e, 'Update failed');
      state = state.copyWith(isLoading: false, error: msg);
      Helpers.showToast(msg, isError: true);
    }
  }
}

final profileProvider = StateNotifierProvider<ProfileNotifier, ProfileState>(
      (ref) => ProfileNotifier(ref),
);