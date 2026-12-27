import '../../../../core/error/app_failure.dart';
import '../../domain/entities/call_session.dart';
import '../../domain/entities/call_types.dart';
import '../../domain/repositories/call_repository.dart';

/// Real [CallRepository] placeholder when `USE_MOCK_DATA=false`.
///
/// Backend signaling endpoints (`/api/v1/calls*`) exist, but Agora RTC media
/// streaming (`agora_rtc_engine` + `AGORA_APP_ID` / `AGORA_APP_CERTIFICATE`)
/// is not yet integrated, so calls report [NotConfiguredFailure] accurately.
class ApiCallRepository implements CallRepository {
  const ApiCallRepository();

  static const _notConfiguredMessage =
      'Audio/video qo‘ng‘iroqlar uchun Agora RTC SDK va server kalitlari hali sozlanmagan.';

  @override
  Future<CallSession> startOutgoingCall({
    required String peerName,
    required CallType type,
  }) {
    throw const NotConfiguredFailure(_notConfiguredMessage);
  }

  @override
  Future<CallSession> receiveIncomingCall({
    required String peerName,
    required CallType type,
  }) {
    throw const NotConfiguredFailure(_notConfiguredMessage);
  }

  @override
  Future<void> acceptCall(String callId) {
    throw const NotConfiguredFailure(_notConfiguredMessage);
  }

  @override
  Future<void> endCall(String callId) async {}
}
