import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/realtime_service.dart';
import '../../data/repositories/mock_call_repository.dart';
import '../../data/services/call_alert_service.dart';
import '../../domain/entities/call_types.dart';
import '../../domain/repositories/call_repository.dart';
import 'call_event.dart';
import 'call_state.dart';

class CallBloc extends Bloc<CallEvent, CallState> {
  CallBloc({
    required this._callRepository,
    RealtimeService? realtimeService,
    CallAlertService? callAlertService,
  }) : _callAlertService = callAlertService,
       super(const CallState()) {
    on<OutgoingCallStarted>(_onOutgoingCallStarted);
    on<IncomingCallReceived>(_onIncomingCallReceived);
    on<CallAccepted>(_onCallAccepted);
    on<CallDeclinedOrEnded>(_onCallDeclinedOrEnded);
    on<CallMuteToggled>(_onMuteToggled);
    on<CallSpeakerToggled>(_onSpeakerToggled);
    on<CallCameraToggled>(_onCameraToggled);
    on<CallDurationTicked>(_onDurationTicked);
    on<CallRealtimeEventReceived>(_onRealtimeEvent);
    on<CallRemoteJoined>(_onRemoteJoined);

    _realtimeSub = realtimeService?.events.listen((payload) {
      add(CallRealtimeEventReceived(payload));
    });
    _remoteUidSub = _callRepository.remoteUidChanges.listen((uid) {
      if (uid != null) {
        add(const CallRemoteJoined());
      }
    });
  }

  final CallRepository _callRepository;
  final CallAlertService? _callAlertService;
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;
  StreamSubscription<int?>? _remoteUidSub;
  Timer? _durationTimer;

  Future<void> _onOutgoingCallStarted(
    OutgoingCallStarted event,
    Emitter<CallState> emit,
  ) async {
    emit(state.copyWith(clearError: true));
    try {
      final session = await _callRepository.startOutgoingCall(
        peerName: event.peerName,
        type: event.type,
        conversationId: event.conversationId,
      );
      emit(CallState(session: session));
      await _callAlertService?.startOutgoingRingback();

      if (_callRepository is MockCallRepository) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (state.session?.callId == session.callId &&
            state.session?.status == CallStatus.connecting) {
          await _callAlertService?.stopAll();
          emit(CallState(
            session: state.session!.copyWith(status: CallStatus.active),
          ));
          _startTimer();
        }
      }
    } on AppFailure catch (e) {
      await _callAlertService?.stopAll();
      emit(CallState(errorMessage: e.message));
    } catch (_) {
      await _callAlertService?.stopAll();
      emit(const CallState(errorMessage: AppStrings.unknownError));
    }
  }

  Future<void> _onIncomingCallReceived(
    IncomingCallReceived event,
    Emitter<CallState> emit,
  ) async {
    emit(state.copyWith(clearError: true));
    try {
      final session = await _callRepository.receiveIncomingCall(
        peerName: event.peerName,
        type: event.type,
        callId: event.callId,
        conversationId: event.conversationId,
      );
      emit(CallState(session: session));
      await _callAlertService?.startIncomingAlert(
        peerName: event.peerName,
        type: event.type,
      );
    } on AppFailure catch (e) {
      await _callAlertService?.stopAll();
      emit(CallState(errorMessage: e.message));
    } catch (_) {
      await _callAlertService?.stopAll();
      emit(const CallState(errorMessage: AppStrings.unknownError));
    }
  }

  Future<void> _onCallAccepted(
    CallAccepted event,
    Emitter<CallState> emit,
  ) async {
    final current = state.session;
    if (current == null) return;
    emit(state.copyWith(clearError: true));
    await _callAlertService?.stopAll();
    try {
      await _callRepository.acceptCall(current.callId);
      emit(CallState(
        session: current.copyWith(status: CallStatus.active, elapsedSeconds: 0),
      ));
      _startTimer();
    } on AppFailure catch (e) {
      emit(CallState(errorMessage: e.message));
    } catch (_) {
      emit(const CallState(errorMessage: AppStrings.unknownError));
    }
  }

  Future<void> _onCallDeclinedOrEnded(
    CallDeclinedOrEnded event,
    Emitter<CallState> emit,
  ) async {
    _durationTimer?.cancel();
    await _callAlertService?.stopAll();
    final current = state.session;
    if (current != null) {
      await _callRepository.endCall(current.callId);
    }
    emit(const CallState());
  }

  Future<void> _onMuteToggled(
    CallMuteToggled event,
    Emitter<CallState> emit,
  ) async {
    final current = state.session;
    if (current == null) return;
    final nextMuted = !current.isMuted;
    await _callRepository.setMuted(nextMuted);
    emit(CallState(session: current.copyWith(isMuted: nextMuted)));
  }

  Future<void> _onSpeakerToggled(
    CallSpeakerToggled event,
    Emitter<CallState> emit,
  ) async {
    final current = state.session;
    if (current == null) return;
    final nextSpeaker = !current.isSpeakerOn;
    await _callRepository.setSpeaker(nextSpeaker);
    emit(CallState(session: current.copyWith(isSpeakerOn: nextSpeaker)));
  }

  Future<void> _onCameraToggled(
    CallCameraToggled event,
    Emitter<CallState> emit,
  ) async {
    final current = state.session;
    if (current == null) return;
    final nextCamera = !current.isCameraOn;
    await _callRepository.setCameraEnabled(nextCamera);
    emit(CallState(session: current.copyWith(isCameraOn: nextCamera)));
  }

  void _onDurationTicked(CallDurationTicked event, Emitter<CallState> emit) {
    final current = state.session;
    if (current == null || current.status != CallStatus.active) return;
    emit(CallState(
      session: current.copyWith(elapsedSeconds: event.seconds),
    ));
  }

  void _onRemoteJoined(CallRemoteJoined event, Emitter<CallState> emit) {
    final current = state.session;
    if (current == null || current.status == CallStatus.active) return;
    unawaited(_callAlertService?.stopAll());
    emit(CallState(
      session: current.copyWith(status: CallStatus.active, elapsedSeconds: 0),
    ));
    _startTimer();
  }

  Future<void> _onRealtimeEvent(
    CallRealtimeEventReceived event,
    Emitter<CallState> emit,
  ) async {
    final payload = event.payload;
    final type = payload['type'] as String?;
    final call = payload['call'] as Map<String, dynamic>?;
    if (call == null) return;

    final callId = call['id'] as String?;
    if (callId == null) return;

    if (type == 'call.incoming') {
      if (state.session != null) return;
      final mediaKind = call['media_kind'] as String?;
      final callType =
          mediaKind == 'video' ? CallType.video : CallType.audio;
      add(
        IncomingCallReceived(
          peerName: 'Kiruvchi qo‘ng‘iroq',
          type: callType,
          callId: callId,
          conversationId: call['conversation_id'] as String?,
        ),
      );
    } else if (type == 'call.updated') {
      final current = state.session;
      if (current == null || current.callId != callId) return;
      final status = call['status'] as String?;
      if (status == 'active' && current.status != CallStatus.active) {
        await _callAlertService?.stopAll();
        emit(CallState(
          session: current.copyWith(
            status: CallStatus.active,
            elapsedSeconds: 0,
          ),
        ));
        _startTimer();
      } else if (status == 'ended' || status == 'missed') {
        _durationTimer?.cancel();
        await _callAlertService?.stopAll();
        await _callRepository.endCall(callId);
        emit(const CallState());
      }
    }
  }

  void _startTimer() {
    _durationTimer?.cancel();
    var seconds = 0;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      seconds++;
      add(CallDurationTicked(seconds));
    });
  }

  @override
  Future<void> close() async {
    _durationTimer?.cancel();
    await _callAlertService?.stopAll();
    await _realtimeSub?.cancel();
    await _remoteUidSub?.cancel();
    return super.close();
  }
}
