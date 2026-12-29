import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../domain/entities/message.dart';

sealed class ConversationEvent extends Equatable {
  const ConversationEvent();

  @override
  List<Object?> get props => [];
}

final class ConversationLoadRequested extends ConversationEvent {
  const ConversationLoadRequested({
    required this.chatId,
    required this.isGroup,
  });

  final String chatId;
  final bool isGroup;

  @override
  List<Object?> get props => [chatId, isGroup];
}

final class ConversationLoadOlderRequested extends ConversationEvent {
  const ConversationLoadOlderRequested();
}

final class ConversationTextSent extends ConversationEvent {
  const ConversationTextSent(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

final class ConversationReplySelected extends ConversationEvent {
  const ConversationReplySelected(this.message);

  final Message? message;

  @override
  List<Object?> get props => [message];
}

final class ConversationEditSelected extends ConversationEvent {
  const ConversationEditSelected(this.message);

  final Message? message;

  @override
  List<Object?> get props => [message];
}

final class ConversationPinToggled extends ConversationEvent {
  const ConversationPinToggled(this.messageId);

  final String messageId;

  @override
  List<Object?> get props => [messageId];
}

final class ConversationDeletedForMe extends ConversationEvent {
  const ConversationDeletedForMe(this.messageId);

  final String messageId;

  @override
  List<Object?> get props => [messageId];
}

final class ConversationDeletedForEveryone extends ConversationEvent {
  const ConversationDeletedForEveryone(this.messageId);

  final String messageId;

  @override
  List<Object?> get props => [messageId];
}

final class ConversationForwarded extends ConversationEvent {
  const ConversationForwarded({
    required this.message,
    required this.targetChatId,
  });

  final Message message;
  final String targetChatId;

  @override
  List<Object?> get props => [message, targetChatId];
}

final class VoiceRecordStarted extends ConversationEvent {
  const VoiceRecordStarted();
}

final class VoiceRecordTicked extends ConversationEvent {
  const VoiceRecordTicked(this.seconds);

  final int seconds;

  @override
  List<Object?> get props => [seconds];
}

final class VoiceRecordCancelled extends ConversationEvent {
  const VoiceRecordCancelled();
}

final class VoiceRecordSent extends ConversationEvent {
  const VoiceRecordSent({required this.audioBytes, required this.fileName});

  final Uint8List audioBytes;
  final String fileName;

  @override
  List<Object?> get props => [audioBytes, fileName];
}

final class VoicePlayToggled extends ConversationEvent {
  const VoicePlayToggled(this.messageId);

  final String messageId;

  @override
  List<Object?> get props => [messageId];
}

final class VoicePlaybackTicked extends ConversationEvent {
  const VoicePlaybackTicked(this.progress);

  final double progress;

  @override
  List<Object?> get props => [progress];
}

final class ConversationRealtimeEventReceived extends ConversationEvent {
  const ConversationRealtimeEventReceived(this.payload);

  final Map<String, dynamic> payload;

  @override
  List<Object?> get props => [payload];
}
