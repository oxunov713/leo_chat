import 'package:equatable/equatable.dart';

import 'message_status.dart';

/// Conversation message domain entity (text or voice).
class Message extends Equatable {
  const Message({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.isMine,
    required this.createdAt,
    required this.kind,
    this.text = '',
    this.status = MessageStatus.sent,
    this.isEdited = false,
    this.isPinned = false,
    this.isDeletedForEveryone = false,
    this.replyToMessageId,
    this.replyToSenderName,
    this.replyToPreview,
    this.forwardedFromName,
    this.voiceDurationSeconds,
    this.attachmentId,
  });

  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final bool isMine;
  final DateTime createdAt;
  final MessageKind kind;
  final String text;
  final MessageStatus status;
  final bool isEdited;
  final bool isPinned;
  final bool isDeletedForEveryone;
  final String? replyToMessageId;
  final String? replyToSenderName;
  final String? replyToPreview;
  final String? forwardedFromName;
  final int? voiceDurationSeconds;
  final String? attachmentId;

  bool get isVoice => kind == MessageKind.voice;

  Message copyWith({
    String? text,
    MessageStatus? status,
    bool? isEdited,
    bool? isPinned,
    bool? isDeletedForEveryone,
  }) {
    return Message(
      id: id,
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      isMine: isMine,
      createdAt: createdAt,
      kind: kind,
      text: text ?? this.text,
      status: status ?? this.status,
      isEdited: isEdited ?? this.isEdited,
      isPinned: isPinned ?? this.isPinned,
      isDeletedForEveryone: isDeletedForEveryone ?? this.isDeletedForEveryone,
      replyToMessageId: replyToMessageId,
      replyToSenderName: replyToSenderName,
      replyToPreview: replyToPreview,
      forwardedFromName: forwardedFromName,
      voiceDurationSeconds: voiceDurationSeconds,
      attachmentId: attachmentId,
    );
  }

  @override
  List<Object?> get props => [
    id,
    chatId,
    senderId,
    senderName,
    isMine,
    createdAt,
    kind,
    text,
    status,
    isEdited,
    isPinned,
    isDeletedForEveryone,
    replyToMessageId,
    replyToSenderName,
    replyToPreview,
    forwardedFromName,
    voiceDurationSeconds,
    attachmentId,
  ];
}
