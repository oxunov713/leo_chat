import 'package:equatable/equatable.dart';

import '../../domain/entities/auth_provider_type.dart';
import '../../domain/entities/auth_user.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

final class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

final class AuthSignInSubmitted extends AuthEvent {
  const AuthSignInSubmitted({
    required this.email,
    required this.password,
  });

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

final class AuthRegisterSubmitted extends AuthEvent {
  const AuthRegisterSubmitted({
    required this.email,
    required this.password,
    required this.firstName,
    required this.lastName,
    required this.username,
  });

  final String email;
  final String password;
  final String firstName;
  final String lastName;
  final String username;

  @override
  List<Object?> get props => [email, password, firstName, lastName, username];
}

final class AuthProviderSignInRequested extends AuthEvent {
  const AuthProviderSignInRequested(this.provider);

  final AuthProviderType provider;

  @override
  List<Object?> get props => [provider];
}

final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

final class AuthErrorCleared extends AuthEvent {
  const AuthErrorCleared();
}

final class AuthExternalSignInSucceeded extends AuthEvent {
  const AuthExternalSignInSucceeded(this.user);

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class AuthExternalErrorOccurred extends AuthEvent {
  const AuthExternalErrorOccurred(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
