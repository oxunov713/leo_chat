import 'package:equatable/equatable.dart';

/// Group participant domain entity.
class GroupMember extends Equatable {
  const GroupMember({
    required this.id,
    required this.fullName,
    required this.username,
    this.bio = '',
    this.isAdmin = false,
    this.isOnline = false,
    this.isCurrentUser = false,
    this.lastSeenAt,
  });

  final String id;
  final String fullName;
  final String username;
  final String bio;
  final bool isAdmin;
  final bool isOnline;
  final bool isCurrentUser;
  final DateTime? lastSeenAt;

  @override
  List<Object?> get props => [
        id,
        fullName,
        username,
        bio,
        isAdmin,
        isOnline,
        isCurrentUser,
        lastSeenAt,
      ];
}
