import '../../domain/entities/call_session.dart';
import '../../domain/entities/call_types.dart';
import '../../domain/repositories/call_repository.dart';

/// Local mock implementation of [CallRepository] for UI preview.
class MockCallRepository implements CallRepository {
  int _counter = 1;

  @override
  Stream<int?> get remoteUidChanges => const Stream.empty();

  @override
  String? get activeChannelId => null;

  @override
  Object? get rtcEngine => null;

  @override
  Future<CallSession> startOutgoingCall({
    required String peerName,
    required CallType type,
    String? conversationId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _counter++;
    return CallSession(
      callId: 'call_$_counter',
      peerName: peerName,
      type: type,
      status: CallStatus.connecting,
      isCameraOn: type == CallType.video,
      isSpeakerOn: type == CallType.video,
    );
  }

  @override
  Future<CallSession> receiveIncomingCall({
    required String peerName,
    required CallType type,
    String? callId,
    String? conversationId,
  }) async {
    _counter++;
    return CallSession(
      callId: callId ?? 'call_$_counter',
      peerName: peerName,
      type: type,
      status: CallStatus.incoming,
      isCameraOn: type == CallType.video,
      isSpeakerOn: type == CallType.video,
    );
  }

  @override
  Future<void> acceptCall(String callId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }

  @override
  Future<void> endCall(String callId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  @override
  Future<void> setMuted(bool muted) async {}

  @override
  Future<void> setSpeaker(bool enabled) async {}

  @override
  Future<void> setCameraEnabled(bool enabled) async {}
}
