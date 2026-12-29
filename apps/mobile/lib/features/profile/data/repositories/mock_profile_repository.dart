import 'dart:typed_data';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

/// Local mock implementation of [ProfileRepository].
class MockProfileRepository implements ProfileRepository {
  UserProfile _profile = const UserProfile(
    id: 'me',
    firstName: 'Amir',
    lastName: 'Karimov',
    username: 'amir_k',
    bio: 'Toshkent • Flutter & Go dasturchi',
  );

  @override
  Future<String?> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async => null;

  @override
  Future<UserProfile> getProfile() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _profile;
  }

  @override
  Future<UserProfile> updateProfile({
    required String firstName,
    required String lastName,
    required String username,
    required String bio,
    String? avatarUrl,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));

    if (firstName.trim().isEmpty || username.trim().isEmpty) {
      throw const ValidationFailure(AppStrings.requiredFieldError);
    }

    _profile = _profile.copyWith(
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      username: username.trim().replaceAll('@', ''),
      bio: bio.trim(),
      avatarUrl: avatarUrl,
    );
    return _profile;
  }
}
