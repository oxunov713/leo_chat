import '../entities/call_session.dart';
import '../entities/call_types.dart';

/// Domain contract for initiating, answering, and ending calls.
///
/// Real Agora RTC + backend signaling adapters will implement this interface
/// once the signaling contract and `AGORA_APP_ID` are configured.
abstract interface class CallRepository {
  Future<CallSession> startOutgoingCall({
    required String peerName,
    required CallType type,
  });

  Future<CallSession> receiveIncomingCall({
    required String peerName,
    required CallType type,
  });

  Future<void> acceptCall(String callId);

  Future<void> endCall(String callId);
}
