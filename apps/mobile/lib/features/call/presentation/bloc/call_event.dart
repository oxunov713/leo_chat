import 'package:equatable/equatable.dart';

import '../../domain/entities/call_types.dart';

sealed class CallEvent extends Equatable {
  const CallEvent();

  @override
  List<Object?> get props => [];
}

final class OutgoingCallStarted extends CallEvent {
  const OutgoingCallStarted({
    required this.peerName,
    required this.type,
    this.conversationId,
  });

  final String peerName;
  final CallType type;
  final String? conversationId;

  @override
  List<Object?> get props => [peerName, type, conversationId];
}

final class IncomingCallReceived extends CallEvent {
  const IncomingCallReceived({
    required this.peerName,
    required this.type,
    this.callId,
    this.conversationId,
  });

  final String peerName;
  final CallType type;
  final String? callId;
  final String? conversationId;

  @override
  List<Object?> get props => [peerName, type, callId, conversationId];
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

final class CallRealtimeEventReceived extends CallEvent {
  const CallRealtimeEventReceived(this.payload);

  final Map<String, dynamic> payload;

  @override
  List<Object?> get props => [payload];
}

final class CallRemoteJoined extends CallEvent {
  const CallRemoteJoined();
}
