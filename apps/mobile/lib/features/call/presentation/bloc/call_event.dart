import 'package:equatable/equatable.dart';

import '../../domain/entities/call_types.dart';

sealed class CallEvent extends Equatable {
  const CallEvent();

  @override
  List<Object?> get props => [];
}

final class OutgoingCallStarted extends CallEvent {
  const OutgoingCallStarted({required this.peerName, required this.type});

  final String peerName;
  final CallType type;

  @override
  List<Object?> get props => [peerName, type];
}

final class IncomingCallReceived extends CallEvent {
  const IncomingCallReceived({required this.peerName, required this.type});

  final String peerName;
  final CallType type;

  @override
  List<Object?> get props => [peerName, type];
}

final class CallAccepted extends CallEvent {
  const CallAccepted();
}

final class CallDeclinedOrEnded extends CallEvent {
  const CallDeclinedOrEnded();
}

final class CallMuteToggled extends CallEvent {
  const CallMuteToggled();
}

final class CallSpeakerToggled extends CallEvent {
  const CallSpeakerToggled();
}

final class CallCameraToggled extends CallEvent {
  const CallCameraToggled();
}

final class CallDurationTicked extends CallEvent {
  const CallDurationTicked(this.seconds);

  final int seconds;

  @override
  List<Object?> get props => [seconds];
}
