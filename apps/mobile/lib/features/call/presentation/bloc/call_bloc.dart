import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/call_types.dart';
import '../../domain/repositories/call_repository.dart';
import 'call_event.dart';
import 'call_state.dart';

class CallBloc extends Bloc<CallEvent, CallState> {
  CallBloc({required this._callRepository}) : super(const CallState()) {
    on<OutgoingCallStarted>(_onOutgoingCallStarted);
    on<IncomingCallReceived>(_onIncomingCallReceived);
    on<CallAccepted>(_onCallAccepted);
    on<CallDeclinedOrEnded>(_onCallDeclinedOrEnded);
    on<CallMuteToggled>(_onMuteToggled);
    on<CallSpeakerToggled>(_onSpeakerToggled);
    on<CallCameraToggled>(_onCameraToggled);
    on<CallDurationTicked>(_onDurationTicked);
  }

  final CallRepository _callRepository;
  Timer? _durationTimer;

  Future<void> _onOutgoingCallStarted(
    OutgoingCallStarted event,
    Emitter<CallState> emit,
  ) async {
    try {
      final session = await _callRepository.startOutgoingCall(
        peerName: event.peerName,
        type: event.type,
      );
      emit(CallState(session: session));

      // Transition to active in mock preview after brief ring.
      await Future<void>.delayed(const Duration(seconds: 1));
      if (state.session?.callId == session.callId &&
          state.session?.status == CallStatus.connecting) {
        emit(CallState(
          session: state.session!.copyWith(status: CallStatus.active),
        ));
        _startTimer();
      }
    } on AppFailure {
      emit(const CallState());
    }
  }

  Future<void> _onIncomingCallReceived(
    IncomingCallReceived event,
    Emitter<CallState> emit,
  ) async {
    try {
      final session = await _callRepository.receiveIncomingCall(
        peerName: event.peerName,
        type: event.type,
      );
      emit(CallState(session: session));
    } on AppFailure {
      emit(const CallState());
    }
  }

  Future<void> _onCallAccepted(
    CallAccepted event,
    Emitter<CallState> emit,
  ) async {
    final current = state.session;
    if (current == null) return;
    await _callRepository.acceptCall(current.callId);
    emit(CallState(
      session: current.copyWith(status: CallStatus.active, elapsedSeconds: 0),
    ));
    _startTimer();
  }

  Future<void> _onCallDeclinedOrEnded(
    CallDeclinedOrEnded event,
    Emitter<CallState> emit,
  ) async {
    _durationTimer?.cancel();
    final current = state.session;
    if (current != null) {
      await _callRepository.endCall(current.callId);
    }
    emit(const CallState());
  }

  void _onMuteToggled(CallMuteToggled event, Emitter<CallState> emit) {
    final current = state.session;
    if (current == null) return;
    emit(CallState(session: current.copyWith(isMuted: !current.isMuted)));
  }

  void _onSpeakerToggled(CallSpeakerToggled event, Emitter<CallState> emit) {
    final current = state.session;
    if (current == null) return;
    emit(CallState(
      session: current.copyWith(isSpeakerOn: !current.isSpeakerOn),
    ));
  }

  void _onCameraToggled(CallCameraToggled event, Emitter<CallState> emit) {
    final current = state.session;
    if (current == null) return;
    emit(CallState(
      session: current.copyWith(isCameraOn: !current.isCameraOn),
    ));
  }

  void _onDurationTicked(CallDurationTicked event, Emitter<CallState> emit) {
    final current = state.session;
    if (current == null || current.status != CallStatus.active) return;
    emit(CallState(
      session: current.copyWith(elapsedSeconds: event.seconds),
    ));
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
  Future<void> close() {
    _durationTimer?.cancel();
    return super.close();
  }
}
