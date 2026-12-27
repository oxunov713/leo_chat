import 'package:equatable/equatable.dart';

/// Group participant domain entity.
class GroupMember extends Equatable {
  const GroupMember({
    required this.id,
    required this.fullName,
    required this.username,
    this.isAdmin = false,
    this.isOnline = false,
  });

  final String id;
  final String fullName;
  final String username;
  final bool isAdmin;
  final bool isOnline;

  @override
  List<Object?> get props => [id, fullName, username, isAdmin, isOnline];
}
