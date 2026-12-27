import 'package:equatable/equatable.dart';

/// User profile domain entity.
class UserProfile extends Equatable {
  const UserProfile({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.bio,
    this.avatarUrl,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String username;
  final String bio;
  final String? avatarUrl;

  String get fullName => '$firstName $lastName'.trim();

  UserProfile copyWith({
    String? firstName,
    String? lastName,
    String? username,
    String? bio,
    String? avatarUrl,
  }) {
    return UserProfile(
      id: id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  @override
  List<Object?> get props => [id, firstName, lastName, username, bio, avatarUrl];
}
