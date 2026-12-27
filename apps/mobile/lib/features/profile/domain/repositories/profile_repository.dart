import '../entities/user_profile.dart';

/// Domain contract for reading and updating the signed-in user's profile.
abstract interface class ProfileRepository {
  Future<UserProfile> getProfile();

  Future<UserProfile> updateProfile({
    required String firstName,
    required String lastName,
    required String username,
    required String bio,
    String? avatarUrl,
  });
}
