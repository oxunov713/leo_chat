import '../../domain/entities/chat_summary.dart';
import '../../domain/entities/chat_type.dart';
import '../../domain/repositories/chat_list_repository.dart';

/// Local mock implementation of [ChatListRepository].
class MockChatListRepository implements ChatListRepository {
  final List<ChatSummary> _chats = [
    ChatSummary(
      id: 'chat_1',
      title: 'Madina Alimova',
      type: ChatType.direct,
      lastMessage: 'Assalomu alaykum! Uchrashuv soat 15:00 da.',
      lastMessageAt: DateTime.now().subtract(const Duration(minutes: 4)),
      unreadCount: 2,
      isOnline: true,
    ),
    ChatSummary(
      id: 'chat_2',
      title: 'Leo Chat Jamoasi',
      type: ChatType.group,
      lastMessage: 'Sardor: Yangi dizayn tayyor bo‘ldi.',
      lastMessageAt: DateTime.now().subtract(const Duration(minutes: 27)),
      unreadCount: 5,
      memberCount: 6,
    ),
    ChatSummary(
      id: 'chat_3',
      title: 'Jasurbek Tursunov',
      type: ChatType.direct,
      lastMessage: 'Ovozli xabar (0:14)',
      lastMessageAt: DateTime.now().subtract(const Duration(hours: 2)),
      unreadCount: 0,
      isOnline: false,
      isLastMessageVoice: true,
    ),
    ChatSummary(
      id: 'chat_4',
      title: 'Flutter Uzbekistan',
      type: ChatType.group,
      lastMessage: 'Dilnoza: BLoC arxitekturasi juda qulay.',
      lastMessageAt: DateTime.now().subtract(const Duration(days: 1)),
      unreadCount: 0,
      memberCount: 24,
    ),
  ];

  @override
  Future<List<ChatSummary>> getChats() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return List<ChatSummary>.unmodifiable(_chats);
  }

  @override
  Future<void> markAsRead(String chatId) async {
    final index = _chats.indexWhere((c) => c.id == chatId);
    if (index != -1) {
      _chats[index] = _chats[index].copyWith(unreadCount: 0);
    }
  }
}
