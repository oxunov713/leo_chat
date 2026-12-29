import '../../../profile/domain/entities/user_profile.dart';
import '../entities/chat_page.dart';
import '../entities/chat_summary.dart';

/// Domain contract for fetching, searching, and creating conversations.
abstract interface class ChatListRepository {
  Future<ChatPage> getChats({bool forceRefresh = false, String? before});

  Future<List<ChatSummary>> syncChats();

  void replaceCachedChats(List<ChatSummary> chats);

  Future<void> markAsRead(String chatId);

  Future<List<UserProfile>> searchUsers(String query);

  Future<ChatSummary> createDirectChat(String userId);

  Future<ChatSummary> createGroupChat({
    required String title,
    required List<String> memberIds,
  });
}
