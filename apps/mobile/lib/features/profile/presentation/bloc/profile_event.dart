import 'package:equatable/equatable.dart';

sealed class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

final class ProfileLoadRequested extends ProfileEvent {
  const ProfileLoadRequested();
}

final class ProfileUpdateSubmitted extends ProfileEvent {
  const ProfileUpdateSubmitted({
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.bio,
    this.avatarUrl,
  });

  final String firstName;
  final String lastName;
  final String username;
  final String bio;
  final String? avatarUrl;

  @override
  List<Object?> get props => [firstName, lastName, username, bio, avatarUrl];
}
