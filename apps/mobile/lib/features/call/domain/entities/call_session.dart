import 'package:equatable/equatable.dart';

import 'call_types.dart';

/// Domain entity representing an audio or video call session.
class CallSession extends Equatable {
  const CallSession({
    required this.callId,
    required this.peerName,
    required this.type,
    required this.status,
    this.isMuted = false,
    this.isSpeakerOn = false,
    this.isCameraOn = true,
    this.elapsedSeconds = 0,
  });

  final String callId;
  final String peerName;
  final CallType type;
  final CallStatus status;
  final bool isMuted;
  final bool isSpeakerOn;
  final bool isCameraOn;
  final int elapsedSeconds;

  CallSession copyWith({
    CallStatus? status,
    bool? isMuted,
    bool? isSpeakerOn,
    bool? isCameraOn,
    int? elapsedSeconds,
  }) {
    return CallSession(
      callId: callId,
      peerName: peerName,
      type: type,
      status: status ?? this.status,
      isMuted: isMuted ?? this.isMuted,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      isCameraOn: isCameraOn ?? this.isCameraOn,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
    );
  }

  @override
  List<Object?> get props => [
        callId,
        peerName,
        type,
        status,
        isMuted,
        isSpeakerOn,
        isCameraOn,
        elapsedSeconds,
      ];
}
