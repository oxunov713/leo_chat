import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/realtime_service.dart';
import '../../data/repositories/api_conversation_repository.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/message.dart';
import '../../domain/entities/message_status.dart';
import '../../domain/repositories/conversation_repository.dart';
import 'conversation_event.dart';
import 'conversation_state.dart';

class ConversationBloc extends Bloc<ConversationEvent, ConversationState> {
  ConversationBloc({
    required ConversationRepository conversationRepository,
    RealtimeService? realtimeService,
    this._currentUserId,
  }) : _repository = conversationRepository,
       _realtime = realtimeService,
       super(const ConversationState()) {
    on<ConversationLoadRequested>(_onLoadRequested);
    on<ConversationLoadOlderRequested>(_onLoadOlderRequested);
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
    on<ConversationRealtimeEventReceived>(_onRealtimeEvent);

    _realtimeSub = _realtime?.events.listen((payload) {
      add(ConversationRealtimeEventReceived(payload));
    });
  }

  final ConversationRepository _repository;
  final RealtimeService? _realtime;
  final String? _currentUserId;
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;
  Timer? _recordTimer;
  Timer? _playbackTimer;
  AudioPlayer? _audioPlayer;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<void>? _completeSubscription;

  Future<void> _onLoadRequested(
    ConversationLoadRequested event,
    Emitter<ConversationState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ConversationStatus.loading,
        chatId: event.chatId,
        clearError: true,
      ),
    );
    try {
      final page = await _repository.getMessages(event.chatId);
      final members = event.isGroup || _repository is ApiConversationRepository
          ? await _repository.getGroupMembers(event.chatId)
          : const <Never>[];
      _realtime?.subscribeConversation(event.chatId, owner: this);
      emit(
        state.copyWith(
          status: ConversationStatus.loaded,
          messages: page.items,
          nextMessageCursor: page.nextCursor,
          clearMessageCursor: page.nextCursor == null,
          isLoadingOlder: false,
          members: members,
        ),
      );
    } on AppFailure catch (e) {
      emit(
        state.copyWith(
          status: ConversationStatus.failure,
          errorMessage: e.message,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: ConversationStatus.failure,
          errorMessage: AppStrings.unknownError,
        ),
      );
    }
  }

  Future<void> _onLoadOlderRequested(
    ConversationLoadOlderRequested event,
    Emitter<ConversationState> emit,
  ) async {
    final cursor = state.nextMessageCursor;
    if (cursor == null || state.isLoadingOlder || state.chatId.isEmpty) return;
    emit(state.copyWith(isLoadingOlder: true));
    try {
      final page = await _repository.getMessages(state.chatId, before: cursor);
      final knownIds = state.messages.map((m) => m.id).toSet();
      final older = page.items.where((m) => !knownIds.contains(m.id)).toList();
      emit(
        state.copyWith(
          messages: [...older, ...state.messages],
          nextMessageCursor: page.nextCursor,
          clearMessageCursor: page.nextCursor == null,
          isLoadingOlder: false,
        ),
      );
    } catch (_) {
      emit(state.copyWith(isLoadingOlder: false));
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
        emit(
          state.copyWith(
            messages: nextMessages,
            isSending: false,
            clearEditing: true,
          ),
        );
      } else {
        final sent = await _repository.sendTextMessage(
          chatId: state.chatId,
          text: trimmed,
          replyTo: state.replyTo,
        );
        emit(
          state.copyWith(
            messages: _upsertMessage(state.messages, sent),
            isSending: false,
            clearReplyTo: true,
          ),
        );
      }
    } catch (_) {
      emit(
        state.copyWith(isSending: false, errorMessage: AppStrings.unknownError),
      );
    }
  }

  void _onReplySelected(
    ConversationReplySelected event,
    Emitter<ConversationState> emit,
  ) {
    emit(
      state.copyWith(
        replyTo: event.message,
        clearReplyTo: event.message == null,
        clearEditing: true,
      ),
    );
  }

  void _onEditSelected(
    ConversationEditSelected event,
    Emitter<ConversationState> emit,
  ) {
    emit(
      state.copyWith(
        editingMessage: event.message,
        clearEditing: event.message == null,
        clearReplyTo: true,
      ),
    );
  }

  Future<void> _onPinToggled(
    ConversationPinToggled event,
    Emitter<ConversationState> emit,
  ) async {
    final target = state.messages.firstWhere(
      (m) => m.id == event.messageId,
      orElse: () => Message(
        id: '',
        chatId: state.chatId,
        senderId: '',
        senderName: '',
        isMine: false,
        createdAt: DateTime.now(),
        kind: MessageKind.text,
      ),
    );
    if (_repository is ApiConversationRepository && target.isPinned) {
      await _repository.unpinMessage(event.messageId);
    } else {
      await _repository.togglePinMessage(
        chatId: state.chatId,
        messageId: event.messageId,
      );
    }
    final nextMessages = state.messages
        .map(
          (m) =>
              m.id == event.messageId ? m.copyWith(isPinned: !m.isPinned) : m,
        )
        .toList();
    emit(state.copyWith(messages: nextMessages));
  }

  Future<void> _onDeletedForMe(
    ConversationDeletedForMe event,
    Emitter<ConversationState> emit,
  ) async {
    await _repository.deleteMessageForMe(
      chatId: state.chatId,
      messageId: event.messageId,
    );
    final nextMessages = state.messages
        .where((m) => m.id != event.messageId)
        .toList();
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
    emit(
      state.copyWith(
        messages: updated.items,
        nextMessageCursor: updated.nextCursor,
        clearMessageCursor: updated.nextCursor == null,
      ),
    );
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
    emit(
      state.copyWith(
        isRecordingVoice: false,
        recordingSeconds: 0,
        isSending: true,
      ),
    );
    try {
      final sent = await _repository.sendVoiceMessage(
        chatId: state.chatId,
        durationSeconds: duration,
        audioBytes: event.audioBytes,
        fileName: event.fileName,
        replyTo: state.replyTo,
      );
      emit(
        state.copyWith(
          messages: _upsertMessage(state.messages, sent),
          isSending: false,
          clearReplyTo: true,
        ),
      );
    } on AppFailure catch (error) {
      emit(state.copyWith(isSending: false, errorMessage: error.message));
    } catch (_) {
      emit(
        state.copyWith(isSending: false, errorMessage: AppStrings.unknownError),
      );
    }
  }

  Future<void> _onVoicePlayToggled(
    VoicePlayToggled event,
    Emitter<ConversationState> emit,
  ) async {
    if (state.playingMessageId == event.messageId) {
      await _audioPlayer?.stop();
      _playbackTimer?.cancel();
      emit(state.copyWith(clearPlaying: true, playbackProgress: 0.0));
      return;
    }

    final message = state.messages.firstWhere((m) => m.id == event.messageId);
    if (message.attachmentId != null) {
      try {
        final bytes = await _repository.getVoiceAudio(message.attachmentId!);
        if (bytes.isNotEmpty) {
          final player = _audioPlayer ??= AudioPlayer();
          await player.stop();
          await _positionSubscription?.cancel();
          await _completeSubscription?.cancel();
          var duration = Duration(seconds: message.voiceDurationSeconds ?? 0);
          _positionSubscription = player.onPositionChanged.listen((position) {
            if (duration.inMilliseconds > 0) {
              add(
                VoicePlaybackTicked(
                  (position.inMilliseconds / duration.inMilliseconds).clamp(
                    0.0,
                    1.0,
                  ),
                ),
              );
            }
          });
          _completeSubscription = player.onPlayerComplete.listen((_) {
            add(const VoicePlaybackTicked(1));
          });
          emit(
            state.copyWith(
              playingMessageId: event.messageId,
              playbackProgress: 0,
            ),
          );
          await player.play(BytesSource(bytes));
          final measured = await player.getDuration();
          if (measured != null && measured > Duration.zero) duration = measured;
          return;
        }
      } on AppFailure catch (error) {
        emit(state.copyWith(errorMessage: error.message));
        return;
      } catch (_) {
        emit(state.copyWith(errorMessage: AppStrings.unknownError));
        return;
      }
    }
    final totalSeconds = message.voiceDurationSeconds ?? 5;
    _playbackTimer?.cancel();
    emit(
      state.copyWith(playingMessageId: event.messageId, playbackProgress: 0.0),
    );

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

  Future<void> _onRealtimeEvent(
    ConversationRealtimeEventReceived event,
    Emitter<ConversationState> emit,
  ) async {
    final payload = event.payload;
    if (payload['conversation_id'] != state.chatId) return;
    final type = payload['type'] as String?;

    switch (type) {
      case 'presence.snapshot':
        final rows = (payload['users'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>();
        emit(state.copyWith(members: _applyPresence(state.members, rows)));
      case 'presence.changed':
        final id = payload['user_id'] as String?;
        if (id == null) return;
        final lastSeen = DateTime.tryParse(
          (payload['last_seen_at'] as String?) ?? '',
        );
        emit(
          state.copyWith(
            members: state.members
                .map(
                  (member) => member.id == id
                      ? GroupMember(
                          id: member.id,
                          fullName: member.fullName,
                          username: member.username,
                          isAdmin: member.isAdmin,
                          isCurrentUser: member.isCurrentUser,
                          isOnline: (payload['is_online'] as bool?) ?? false,
                          lastSeenAt: lastSeen,
                        )
                      : member,
                )
                .toList(),
          ),
        );
      case 'typing.changed':
        final id = payload['user_id'] as String?;
        if (id == null) return;
        final typing = {...state.typingUserIds};
        if (payload['is_typing'] == true) {
          typing.add(id);
        } else {
          typing.remove(id);
        }
        emit(state.copyWith(typingUserIds: typing));
      case 'conversation.member_added':
        await _refreshMembers(emit);
      case 'conversation.member_removed':
        final id = payload['user_id'] as String?;
        if (id == null) return;
        final removedCurrentUser = state.members.any(
          (member) => member.id == id && member.isCurrentUser,
        );
        emit(
          state.copyWith(
            members: state.members.where((member) => member.id != id).toList(),
          ),
        );
        if (removedCurrentUser) {
          _realtime?.unsubscribeConversation(state.chatId, owner: this);
        }
      case 'message.created':
        final raw = payload['message'] as Map<String, dynamic>?;
        if (raw == null) return;
        final id = raw['id'] as String;
        if (state.messages.any((m) => m.id == id)) return;
        final senderId = (raw['sender_id'] as String?) ?? '';
        final isMine = _currentUserId != null && senderId == _currentUserId;
        final memberName = state.members
            .where((m) => m.id == senderId)
            .map((m) => m.fullName)
            .firstOrNull;
        final msg = Message(
          id: id,
          chatId: state.chatId,
          senderId: senderId,
          senderName: memberName ?? (isMine ? 'Siz' : 'Foydalanuvchi'),
          isMine: isMine,
          createdAt:
              (DateTime.tryParse((raw['created_at'] as String?) ?? '') ??
                      DateTime.now())
                  .toLocal(),
          kind:
              ((raw['kind'] as String?) == 'voice' ||
                  (raw['kind'] as String?) == 'audio')
              ? MessageKind.voice
              : MessageKind.text,
          text: (raw['body'] as String?) ?? '',
          status: MessageStatus.delivered,
          replyToMessageId: raw['reply_to_message_id'] as String?,
        );
        emit(state.copyWith(messages: [...state.messages, msg]));
        if (!isMine && state.chatId.isNotEmpty) {
          unawaited(
            _repository
                .markAsRead(chatId: state.chatId, messageId: id)
                .catchError((_) {}),
          );
        }
      case 'message.updated':
        final raw = payload['message'] as Map<String, dynamic>?;
        if (raw == null) return;
        final id = raw['id'] as String;
        final next = state.messages
            .map(
              (m) => m.id == id
                  ? m.copyWith(
                      text: (raw['body'] as String?) ?? m.text,
                      isEdited: true,
                    )
                  : m,
            )
            .toList();
        emit(state.copyWith(messages: next));
      case 'message.deleted':
        final id = payload['message_id'] as String?;
        final scope = payload['scope'] as String?;
        if (id == null) return;
        if (scope == 'me') {
          emit(
            state.copyWith(
              messages: state.messages.where((m) => m.id != id).toList(),
            ),
          );
        } else {
          final next = state.messages
              .map(
                (m) => m.id == id
                    ? m.copyWith(
                        isDeletedForEveryone: true,
                        isPinned: false,
                        text: AppStrings.deletedMessageText,
                      )
                    : m,
              )
              .toList();
          emit(state.copyWith(messages: next));
        }
      case 'message.pinned':
        final id = payload['message_id'] as String?;
        final pinned = (payload['pinned'] as bool?) ?? false;
        if (id == null) return;
        final next = state.messages
            .map((m) => m.id == id ? m.copyWith(isPinned: pinned) : m)
            .toList();
        emit(state.copyWith(messages: next));
      case 'message.read':
        final readerId = payload['user_id'] as String?;
        if (readerId != null &&
            _currentUserId != null &&
            readerId == _currentUserId) {
          return;
        }
        final throughId = payload['through_message_id'] as String?;
        if (throughId == null) return;
        final idx = state.messages.indexWhere((m) => m.id == throughId);
        if (idx == -1) return;
        final next = <Message>[];
        for (var i = 0; i < state.messages.length; i++) {
          final m = state.messages[i];
          next.add(
            i <= idx && m.isMine ? m.copyWith(status: MessageStatus.read) : m,
          );
        }
        emit(state.copyWith(messages: next));
    }
  }

  List<Message> _upsertMessage(List<Message> current, Message incoming) {
    final index = current.indexWhere((m) => m.id == incoming.id);
    if (index == -1) {
      return [...current, incoming];
    }
    final existing = current[index];
    final merged = incoming.copyWith(
      status: existing.status == MessageStatus.read
          ? MessageStatus.read
          : incoming.status,
    );
    final next = [...current];
    next[index] = merged;
    return next;
  }

  List<GroupMember> _applyPresence(
    List<GroupMember> members,
    Iterable<Map<String, dynamic>> rows,
  ) {
    final presence = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final id = row['user_id'] as String?;
      if (id != null) presence[id] = row;
    }
    return members.map((member) {
      final row = presence[member.id];
      if (row == null) return member;
      return GroupMember(
        id: member.id,
        fullName: member.fullName,
        username: member.username,
        isAdmin: member.isAdmin,
        isCurrentUser: member.isCurrentUser,
        isOnline: (row['is_online'] as bool?) ?? false,
        lastSeenAt: DateTime.tryParse((row['last_seen_at'] as String?) ?? ''),
      );
    }).toList();
  }

  Future<void> _refreshMembers(Emitter<ConversationState> emit) async {
    try {
      final members = await _repository.getGroupMembers(state.chatId);
      emit(state.copyWith(members: members));
    } catch (_) {
      // Keep the current member list when a refresh fails.
    }
  }

  @override
  Future<void> close() async {
    if (state.chatId.isNotEmpty) {
      _realtime?.unsubscribeConversation(state.chatId, owner: this);
    }
    _realtimeSub?.cancel();
    _recordTimer?.cancel();
    _playbackTimer?.cancel();
    await _positionSubscription?.cancel();
    await _completeSubscription?.cancel();
    await _audioPlayer?.dispose();
    return super.close();
  }
}
