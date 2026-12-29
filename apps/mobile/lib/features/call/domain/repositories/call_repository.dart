import '../entities/call_session.dart';
import '../entities/call_types.dart';

/// Domain contract for initiating, answering, and ending calls.
abstract interface class CallRepository {
  Stream<int?> get remoteUidChanges;

  String? get activeChannelId;

  Object? get rtcEngine;

  Future<CallSession> startOutgoingCall({
    required String peerName,
    required CallType type,
    String? conversationId,
  });

  Future<CallSession> receiveIncomingCall({
    required String peerName,
    required CallType type,
    String? callId,
    String? conversationId,
  });

  Future<void> acceptCall(String callId);

  Future<void> endCall(String callId);

  Future<void> setMuted(bool muted);

  Future<void> setSpeaker(bool enabled);

  Future<void> setCameraEnabled(bool enabled);
}
