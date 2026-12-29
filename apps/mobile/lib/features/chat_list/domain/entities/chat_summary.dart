import 'package:equatable/equatable.dart';

import 'chat_type.dart';

/// Summary model displayed in the chat list.
class ChatSummary extends Equatable {
  const ChatSummary({
    required this.id,
    required this.title,
    required this.type,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
    this.isOnline = false,
    this.isLastMessageVoice = false,
    this.memberCount = 2,
    this.avatarUrl,
    this.lastMessageId,
  });

  final String id;
  final String title;
  final ChatType type;
  final String lastMessage;
  final DateTime lastMessageAt;
  final int unreadCount;
  final bool isOnline;
  final bool isLastMessageVoice;
  final int memberCount;
  final String? avatarUrl;
  final String? lastMessageId;

  bool get isGroup => type == ChatType.group;

  ChatSummary copyWith({
    String? title,
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
    bool? isOnline,
    bool? isLastMessageVoice,
    String? lastMessageId,
  }) {
    return ChatSummary(
      id: id,
      title: title ?? this.title,
      type: type,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      isOnline: isOnline ?? this.isOnline,
      isLastMessageVoice: isLastMessageVoice ?? this.isLastMessageVoice,
      memberCount: memberCount,
      avatarUrl: avatarUrl,
      lastMessageId: lastMessageId ?? this.lastMessageId,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        type,
        lastMessage,
        lastMessageAt,
        unreadCount,
        isOnline,
        isLastMessageVoice,
        memberCount,
        avatarUrl,
        lastMessageId,
      ];
}
