import 'package:equatable/equatable.dart';

import '../../domain/entities/call_session.dart';

class CallState extends Equatable {
  const CallState({this.session});

  final CallSession? session;

  CallState copyWith({CallSession? session, bool clearSession = false}) {
    return CallState(
      session: clearSession ? null : (session ?? this.session),
    );
  }

  @override
  List<Object?> get props => [session];
}
