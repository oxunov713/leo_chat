import '../entities/chat_summary.dart';

/// Domain contract for fetching and searching conversations.
abstract interface class ChatListRepository {
  Future<List<ChatSummary>> getChats();

  Future<void> markAsRead(String chatId);
}
