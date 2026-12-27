import 'package:equatable/equatable.dart';

/// Authenticated user domain entity.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.username,
    this.bio = '',
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String username;
  final String bio;
  final String? avatarUrl;

  String get fullName => '$firstName $lastName'.trim();

  @override
  List<Object?> get props => [
        id,
        email,
        firstName,
        lastName,
        username,
        bio,
        avatarUrl,
      ];
}
