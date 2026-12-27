import 'package:equatable/equatable.dart';

/// Base failure type for domain and data layers.
abstract class AppFailure extends Equatable {
  const AppFailure(this.message, {this.code});

  final String message;
  final String? code;

  @override
  List<Object?> get props => [message, code];
}

class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, {super.code});
}

class NetworkFailure extends AppFailure {
  const NetworkFailure(super.message, {super.code});
}

class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure(super.message, {super.code});
}

class NotConfiguredFailure extends AppFailure {
  const NotConfiguredFailure(super.message, {super.code});
}

class ApiFailure extends AppFailure {
  const ApiFailure(super.message, {super.code, this.statusCode});

  final int? statusCode;

  @override
  List<Object?> get props => [message, code, statusCode];
}

class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure(super.message, {super.code});
}
