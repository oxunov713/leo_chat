import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../domain/repositories/conversation_repository.dart';
import 'conversation_event.dart';
import 'conversation_state.dart';

class ConversationBloc extends Bloc<ConversationEvent, ConversationState> {
  ConversationBloc({required ConversationRepository conversationRepository})
      : _repository = conversationRepository,
        super(const ConversationState()) {
    on<ConversationLoadRequested>(_onLoadRequested);
    on<ConversationTextSent>(_onTextSent);
    on<ConversationReplySelected>(_onReplySelected);
    on<ConversationEditSelected>(_onEditSelected);
    on<ConversationPinToggled>(_onPinToggled);
    on<ConversationDeletedForMe>(_onDeletedForMe);
    on<ConversationDeletedForEveryone>(_onDeletedForEveryone);
    on<ConversationForwarded>(_onForwarded);
    on<VoiceRecordStarted>(_onVoiceRecordStarted);
    on<VoiceRecordTicked>(_onVoiceRecordTicked);
    on<VoiceRecordCancelled>(_onVoiceRecordCancelled);
    on<VoiceRecordSent>(_onVoiceRecordSent);
    on<VoicePlayToggled>(_onVoicePlayToggled);
    on<VoicePlaybackTicked>(_onVoicePlaybackTicked);
  }

  final ConversationRepository _repository;
  Timer? _recordTimer;
  Timer? _playbackTimer;

  Future<void> _onLoadRequested(
    ConversationLoadRequested event,
    Emitter<ConversationState> emit,
  ) async {
    emit(state.copyWith(
      status: ConversationStatus.loading,
      chatId: event.chatId,
      clearError: true,
    ));
    try {
      final messages = await _repository.getMessages(event.chatId);
      final members = event.isGroup
          ? await _repository.getGroupMembers(event.chatId)
          : const <Never>[];
      emit(state.copyWith(
        status: ConversationStatus.loaded,
        messages: messages,
        members: members,
      ));
    } on AppFailure catch (e) {
      emit(state.copyWith(
        status: ConversationStatus.failure,
        errorMessage: e.message,
      ));
    } catch (_) {
      emit(state.copyWith(
        status: ConversationStatus.failure,
        errorMessage: AppStrings.unknownError,
      ));
    }
  }

  Future<void> _onTextSent(
    ConversationTextSent event,
    Emitter<ConversationState> emit,
  ) async {
    final trimmed = event.text.trim();
    if (trimmed.isEmpty) return;

    emit(state.copyWith(isSending: true));
    try {
      if (state.editingMessage != null) {
        final target = state.editingMessage!;
        final updated = await _repository.editMessage(
          chatId: state.chatId,
          messageId: target.id,
          newText: trimmed,
        );
        final nextMessages = state.messages
            .map((m) => m.id == updated.id ? updated : m)
            .toList();
        emit(state.copyWith(
          messages: nextMessages,
          isSending: false,
          clearEditing: true,
        ));
      } else {
        final sent = await _repository.sendTextMessage(
          chatId: state.chatId,
          text: trimmed,
          replyTo: state.replyTo,
        );
        emit(state.copyWith(
          messages: [...state.messages, sent],
          isSending: false,
          clearReplyTo: true,
        ));
      }
    } catch (_) {
      emit(state.copyWith(
        isSending: false,
        errorMessage: AppStrings.unknownError,
      ));
    }
  }

  void _onReplySelected(
    ConversationReplySelected event,
    Emitter<ConversationState> emit,
  ) {
    emit(state.copyWith(
      replyTo: event.message,
      clearReplyTo: event.message == null,
      clearEditing: true,
    ));
  }

  void _onEditSelected(
    ConversationEditSelected event,
    Emitter<ConversationState> emit,
  ) {
    emit(state.copyWith(
      editingMessage: event.message,
      clearEditing: event.message == null,
      clearReplyTo: true,
    ));
  }

  Future<void> _onPinToggled(
    ConversationPinToggled event,
    Emitter<ConversationState> emit,
  ) async {
    await _repository.togglePinMessage(
      chatId: state.chatId,
      messageId: event.messageId,
    );
    final updated = await _repository.getMessages(state.chatId);
    emit(state.copyWith(messages: updated));
  }

  Future<void> _onDeletedForMe(
    ConversationDeletedForMe event,
    Emitter<ConversationState> emit,
  ) async {
    await _repository.deleteMessageForMe(
      chatId: state.chatId,
      messageId: event.messageId,
    );
    final nextMessages =
        state.messages.where((m) => m.id != event.messageId).toList();
    emit(state.copyWith(messages: nextMessages));
  }

  Future<void> _onDeletedForEveryone(
    ConversationDeletedForEveryone event,
    Emitter<ConversationState> emit,
  ) async {
    await _repository.deleteMessageForEveryone(
      chatId: state.chatId,
      messageId: event.messageId,
    );
    final updated = await _repository.getMessages(state.chatId);
    emit(state.copyWith(messages: updated));
  }

  Future<void> _onForwarded(
    ConversationForwarded event,
    Emitter<ConversationState> emit,
  ) async {
    await _repository.forwardMessage(
      message: event.message,
      targetChatId: event.targetChatId,
    );
  }

  void _onVoiceRecordStarted(
    VoiceRecordStarted event,
    Emitter<ConversationState> emit,
  ) {
    _recordTimer?.cancel();
    emit(state.copyWith(isRecordingVoice: true, recordingSeconds: 0));
    var elapsed = 0;
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsed++;
      add(VoiceRecordTicked(elapsed));
    });
  }

  void _onVoiceRecordTicked(
    VoiceRecordTicked event,
    Emitter<ConversationState> emit,
  ) {
    if (state.isRecordingVoice) {
      emit(state.copyWith(recordingSeconds: event.seconds));
    }
  }

  void _onVoiceRecordCancelled(
    VoiceRecordCancelled event,
    Emitter<ConversationState> emit,
  ) {
    _recordTimer?.cancel();
    emit(state.copyWith(isRecordingVoice: false, recordingSeconds: 0));
  }

  Future<void> _onVoiceRecordSent(
    VoiceRecordSent event,
    Emitter<ConversationState> emit,
  ) async {
    _recordTimer?.cancel();
    final duration = state.recordingSeconds;
    emit(state.copyWith(
      isRecordingVoice: false,
      recordingSeconds: 0,
      isSending: true,
    ));
    final sent = await _repository.sendVoiceMessage(
      chatId: state.chatId,
      durationSeconds: duration,
      replyTo: state.replyTo,
    );
    emit(state.copyWith(
      messages: [...state.messages, sent],
      isSending: false,
      clearReplyTo: true,
    ));
  }

  void _onVoicePlayToggled(
    VoicePlayToggled event,
    Emitter<ConversationState> emit,
  ) {
    if (state.playingMessageId == event.messageId) {
      _playbackTimer?.cancel();
      emit(state.copyWith(clearPlaying: true, playbackProgress: 0.0));
      return;
    }

    final message = state.messages.firstWhere((m) => m.id == event.messageId);
    final totalSeconds = message.voiceDurationSeconds ?? 5;
    _playbackTimer?.cancel();
    emit(state.copyWith(
      playingMessageId: event.messageId,
      playbackProgress: 0.0,
    ));

    var tick = 0;
    final totalTicks = totalSeconds * 5;
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 200), (t) {
      tick++;
      final progress = tick / totalTicks;
      if (progress >= 1.0) {
        t.cancel();
        add(const VoicePlaybackTicked(1.0));
      } else {
        add(VoicePlaybackTicked(progress));
      }
    });
  }

  void _onVoicePlaybackTicked(
    VoicePlaybackTicked event,
    Emitter<ConversationState> emit,
  ) {
    if (event.progress >= 1.0) {
      emit(state.copyWith(clearPlaying: true, playbackProgress: 0.0));
    } else {
      emit(state.copyWith(playbackProgress: event.progress));
    }
  }

  @override
  Future<void> close() {
    _recordTimer?.cancel();
    _playbackTimer?.cancel();
    return super.close();
  }
}
