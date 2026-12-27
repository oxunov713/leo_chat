import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/entities/chat_summary.dart';
import '../../domain/entities/chat_type.dart';
import '../../domain/repositories/chat_list_repository.dart';

/// Real HTTP implementation of [ChatListRepository] backed by
/// `/api/v1/conversations` and `/api/v1/users/search`.
class ApiChatListRepository implements ChatListRepository {
  ApiChatListRepository({
    required ApiClient apiClient,
    required this._tokenStorage,
  }) : _api = apiClient;

  final ApiClient _api;
  final TokenStorage _tokenStorage;

  @override
  Future<List<ChatSummary>> getChats() async {
    final myUserId = await _tokenStorage.getUserId();
    final data = await _api.get('/conversations') as Map<String, dynamic>;
    final rawItems = (data['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();

    return Future.wait(
      rawItems.map((raw) => _hydrateConversation(raw, myUserId)),
    );
  }

  Future<ChatSummary> _hydrateConversation(
    Map<String, dynamic> raw,
    String? myUserId,
  ) async {
    final id = raw['id'] as String;
    final kind = (raw['kind'] as String?) == 'group'
        ? ChatType.group
        : ChatType.direct;
    final rawTitle = (raw['title'] as String?)?.trim();
    final updatedAt = DateTime.tryParse((raw['updated_at'] as String?) ?? '') ??
        DateTime.now();

    String resolvedTitle = rawTitle != null && rawTitle.isNotEmpty
        ? rawTitle
        : (kind == ChatType.group ? AppStrings.groupLabel : AppStrings.directLabel);
    int memberCount = 2;

    try {
      final membersRes =
          await _api.get('/conversations/$id/members') as Map<String, dynamic>;
      final members = (membersRes['items'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      memberCount = members.length;

      if (kind == ChatType.direct && (rawTitle == null || rawTitle.isEmpty)) {
        final other = members.firstWhere(
          (m) => m['id'] != myUserId,
          orElse: () => members.isNotEmpty ? members.first : const {},
        );
        if (other.isNotEmpty) {
          final first = (other['first_name'] as String?) ?? '';
          final last = (other['last_name'] as String?) ?? '';
          final full = '$first $last'.trim();
          resolvedTitle =
              full.isNotEmpty ? full : '@${other['username'] ?? ''}';
        }
      }
    } catch (_) {
      // Keep fallback title if member lookup fails.
    }

    String lastMessage = '';
    DateTime lastMessageAt = updatedAt;
    bool isLastVoice = false;

    try {
      final msgRes = await _api.get(
        '/conversations/$id/messages',
        queryParameters: const {'limit': '1'},
      ) as Map<String, dynamic>;
      final items = (msgRes['items'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      if (items.isNotEmpty) {
        final last = items.first;
        final isDeleted = last['deleted_at'] != null;
        final msgKind = last['kind'] as String? ?? 'text';
        isLastVoice = !isDeleted && (msgKind == 'voice' || msgKind == 'audio');
        if (isDeleted) {
          lastMessage = AppStrings.deletedMessageText;
        } else if (isLastVoice) {
          lastMessage = AppStrings.voiceMessagePreview;
        } else {
          lastMessage = (last['body'] as String?) ?? '';
        }
        lastMessageAt =
            DateTime.tryParse((last['created_at'] as String?) ?? '') ??
                updatedAt;
      }
    } catch (_) {
      // Keep empty preview if message lookup fails.
    }

    return ChatSummary(
      id: id,
      title: resolvedTitle,
      type: kind,
      lastMessage: lastMessage,
      lastMessageAt: lastMessageAt,
      unreadCount: 0, // Backend GET /conversations does not expose unread_count.
      memberCount: memberCount,
      isLastMessageVoice: isLastVoice,
    );
  }

  @override
  Future<void> markAsRead(String chatId) async {
    // Read cursor advancement requires a message_id via
    // POST /conversations/{id}/read when messages are loaded.
  }

  @override
  Future<List<UserProfile>> searchUsers(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];
    final data = await _api.get(
      '/users/search',
      queryParameters: {'q': trimmed, 'limit': '20'},
    ) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    return items
        .map(
          (u) => UserProfile(
            id: u['id'] as String,
            firstName: (u['first_name'] as String?) ?? '',
            lastName: (u['last_name'] as String?) ?? '',
            username: (u['username'] as String?) ?? '',
            bio: (u['bio'] as String?) ?? '',
            avatarUrl: u['avatar_url'] as String?,
          ),
        )
        .toList();
  }

  @override
  Future<ChatSummary> createDirectChat(String userId) async {
    final myUserId = await _tokenStorage.getUserId();
    final created = await _api.post(
      '/conversations',
      body: {
        'kind': 'direct',
        'user_id': userId,
      },
    ) as Map<String, dynamic>;
    return _hydrateConversation(created, myUserId);
  }

  @override
  Future<ChatSummary> createGroupChat({
    required String title,
    required List<String> memberIds,
  }) async {
    final myUserId = await _tokenStorage.getUserId();
    final created = await _api.post(
      '/conversations',
      body: {
        'kind': 'group',
        'title': title.trim(),
        'member_ids': memberIds,
      },
    ) as Map<String, dynamic>;
    return _hydrateConversation(created, myUserId);
  }
}
