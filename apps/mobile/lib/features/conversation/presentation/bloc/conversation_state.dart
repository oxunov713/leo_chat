import 'package:equatable/equatable.dart';

import '../../domain/entities/group_member.dart';
import '../../domain/entities/message.dart';

enum ConversationStatus { initial, loading, loaded, failure }

class ConversationState extends Equatable {
  const ConversationState({
    this.status = ConversationStatus.initial,
    this.chatId = '',
    this.messages = const [],
    this.nextMessageCursor,
    this.isLoadingOlder = false,
    this.members = const [],
    this.typingUserIds = const {},
    this.replyTo,
    this.editingMessage,
    this.isRecordingVoice = false,
    this.recordingSeconds = 0,
    this.playingMessageId,
    this.playbackProgress = 0.0,
    this.isSending = false,
    this.errorMessage,
  });

  final ConversationStatus status;
  final String chatId;
  final List<Message> messages;
  final String? nextMessageCursor;
  final bool isLoadingOlder;
  bool get hasOlderMessages => nextMessageCursor != null;
  final List<GroupMember> members;
  final Set<String> typingUserIds;
  final Message? replyTo;
  final Message? editingMessage;
  final bool isRecordingVoice;
  final int recordingSeconds;
  final String? playingMessageId;
  final double playbackProgress;
  final bool isSending;
  final String? errorMessage;

  Message? get pinnedMessage {
    for (final m in messages) {
      if (m.isPinned && !m.isDeletedForEveryone) return m;
    }
    return null;
  }

  ConversationState copyWith({
    ConversationStatus? status,
    String? chatId,
    List<Message>? messages,
    String? nextMessageCursor,
    bool clearMessageCursor = false,
    bool? isLoadingOlder,
    List<GroupMember>? members,
    Set<String>? typingUserIds,
    Message? replyTo,
    bool clearReplyTo = false,
    Message? editingMessage,
    bool clearEditing = false,
    bool? isRecordingVoice,
    int? recordingSeconds,
    String? playingMessageId,
    bool clearPlaying = false,
    double? playbackProgress,
    bool? isSending,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ConversationState(
      status: status ?? this.status,
      chatId: chatId ?? this.chatId,
      messages: messages ?? this.messages,
      nextMessageCursor: clearMessageCursor
          ? null
          : (nextMessageCursor ?? this.nextMessageCursor),
      isLoadingOlder: isLoadingOlder ?? this.isLoadingOlder,
      members: members ?? this.members,
      typingUserIds: typingUserIds ?? this.typingUserIds,
      replyTo: clearReplyTo ? null : (replyTo ?? this.replyTo),
      editingMessage:
          clearEditing ? null : (editingMessage ?? this.editingMessage),
      isRecordingVoice: isRecordingVoice ?? this.isRecordingVoice,
      recordingSeconds: recordingSeconds ?? this.recordingSeconds,
      playingMessageId:
          clearPlaying ? null : (playingMessageId ?? this.playingMessageId),
      playbackProgress: playbackProgress ?? this.playbackProgress,
      isSending: isSending ?? this.isSending,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        chatId,
        messages,
        nextMessageCursor,
        isLoadingOlder,
        members,
        typingUserIds,
        replyTo,
        editingMessage,
        isRecordingVoice,
        recordingSeconds,
        playingMessageId,
        playbackProgress,
        isSending,
        errorMessage,
      ];
}
