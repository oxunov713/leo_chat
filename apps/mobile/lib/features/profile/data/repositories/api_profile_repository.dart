import 'dart:typed_data';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

/// Real HTTP implementation of [ProfileRepository] backed by `/api/v1/me`.
class ApiProfileRepository implements ProfileRepository {
  ApiProfileRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  @override
  Future<String?> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final json = await _api.postMultipartBytes(
      '/media/avatar',
      fieldName: 'file',
      fileName: fileName,
      bytes: bytes,
    ) as Map<String, dynamic>;
    return json['avatar_url'] as String?;
  }

  @override
  Future<UserProfile> getProfile() async {
    final json = await _api.get('/me') as Map<String, dynamic>;
    return _mapProfile(json);
  }

  @override
  Future<UserProfile> updateProfile({
    required String firstName,
    required String lastName,
    required String username,
    required String bio,
    String? avatarUrl,
  }) async {
    final cleanUsername = username.trim().replaceAll('@', '').toLowerCase();
    final cleanFirst = firstName.trim();
    if (cleanFirst.isEmpty || cleanUsername.isEmpty) {
      throw const ValidationFailure(AppStrings.requiredFieldError);
    }

    // Backend PATCH /api/v1/me accepts username, first_name, last_name, bio only.
    final json = await _api.patch(
      '/me',
      body: {
        'username': cleanUsername,
        'first_name': cleanFirst,
        'last_name': lastName.trim(),
        'bio': bio.trim(),
      },
    ) as Map<String, dynamic>;
    return _mapProfile(json);
  }

  UserProfile _mapProfile(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      firstName: (json['first_name'] as String?) ?? '',
      lastName: (json['last_name'] as String?) ?? '',
      username: (json['username'] as String?) ?? '',
      bio: (json['bio'] as String?) ?? '',
      avatarUrl: json['avatar_url'] as String?,
    );
  }
}
