import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/entities/chat_page.dart';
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
  Future<ChatPage> getChats({bool forceRefresh = false, String? before}) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return ChatPage(
      items: List<ChatSummary>.unmodifiable(_chats),
      nextCursor: null,
    );
  }

  @override
  Future<List<ChatSummary>> syncChats() async => const [];

  @override
  void replaceCachedChats(List<ChatSummary> chats) {
    _chats
      ..clear()
      ..addAll(chats);
  }

  @override
  Future<void> markAsRead(String chatId) async {
    final index = _chats.indexWhere((c) => c.id == chatId);
    if (index != -1) {
      _chats[index] = _chats[index].copyWith(unreadCount: 0);
    }
  }

  @override
  Future<List<UserProfile>> searchUsers(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = query.trim().toLowerCase();
    const mockUsers = [
      UserProfile(
        id: 'u_madina',
        firstName: 'Madina',
        lastName: 'Alimova',
        username: 'madina_a',
        bio: 'Product Designer',
      ),
      UserProfile(
        id: 'u_sardor',
        firstName: 'Sardorbek',
        lastName: 'Valiyev',
        username: 'sardor_v',
        bio: 'Go Backend',
      ),
    ];
    return mockUsers
        .where(
          (u) =>
              u.fullName.toLowerCase().contains(q) ||
              u.username.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Future<ChatSummary> createDirectChat(String userId) async {
    final chat = ChatSummary(
      id: 'chat_new_$userId',
      title: 'Yangi suhbat',
      type: ChatType.direct,
      lastMessage: '',
      lastMessageAt: DateTime.now(),
      unreadCount: 0,
    );
    _chats.insert(0, chat);
    return chat;
  }

  @override
  Future<ChatSummary> createGroupChat({
    required String title,
    required List<String> memberIds,
  }) async {
    final chat = ChatSummary(
      id: 'group_new_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      type: ChatType.group,
      lastMessage: '',
      lastMessageAt: DateTime.now(),
      unreadCount: 0,
      memberCount: memberIds.length + 1,
    );
    _chats.insert(0, chat);
    return chat;
  }
}
