import 'package:equatable/equatable.dart';

import '../../domain/entities/chat_summary.dart';

enum ChatListStatus { initial, loading, loaded, failure }

class ChatListState extends Equatable {
  const ChatListState({
    this.status = ChatListStatus.initial,
    this.allChats = const [],
    this.searchQuery = '',
    this.errorMessage,
  });

  final ChatListStatus status;
  final List<ChatSummary> allChats;
  final String searchQuery;
  final String? errorMessage;

  List<ChatSummary> get filteredChats {
    final q = searchQuery.trim().toLowerCase();
    if (q.isEmpty) return allChats;
    return allChats
        .where(
          (chat) =>
              chat.title.toLowerCase().contains(q) ||
              chat.lastMessage.toLowerCase().contains(q),
        )
        .toList();
  }

  ChatListState copyWith({
    ChatListStatus? status,
    List<ChatSummary>? allChats,
    String? searchQuery,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatListState(
      status: status ?? this.status,
      allChats: allChats ?? this.allChats,
      searchQuery: searchQuery ?? this.searchQuery,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, allChats, searchQuery, errorMessage];
}
