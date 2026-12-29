import 'package:equatable/equatable.dart';

import '../../domain/entities/call_session.dart';

class CallState extends Equatable {
  const CallState({this.session, this.errorMessage});

  final CallSession? session;
  final String? errorMessage;

  CallState copyWith({
    CallSession? session,
    bool clearSession = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CallState(
      session: clearSession ? null : (session ?? this.session),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [session, errorMessage];
}
