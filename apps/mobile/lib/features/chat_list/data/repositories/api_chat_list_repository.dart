import 'dart:async';
import 'dart:convert';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/entities/chat_page.dart';
import '../../domain/entities/chat_summary.dart';
import '../../domain/entities/chat_type.dart';
import '../../domain/repositories/chat_list_repository.dart';

/// Real HTTP implementation of [ChatListRepository] backed by
/// `/api/v1/conversations` and `/api/v1/users/search`.
class ApiChatListRepository implements ChatListRepository {
  ApiChatListRepository({
    required ApiClient apiClient,
    required TokenStorage tokenStorage,
  }) : _api = apiClient,
       _tokenStorage = tokenStorage;

  final ApiClient _api;
  final TokenStorage _tokenStorage;
  List<ChatSummary>? _cachedChats;
  String? _nextCursor;
  String? _persistedCursor;
  String? _syncCursor;
  String? _loadedCacheUserId;

  @override
  Future<ChatPage> getChats({bool forceRefresh = false, String? before}) async {
    final userId = await _tokenStorage.getUserId();
    if (userId != _loadedCacheUserId) {
      _cachedChats = null;
      _nextCursor = null;
      _persistedCursor = null;
      _syncCursor = null;
      _loadedCacheUserId = userId;
      if (userId != null) await _loadPersistedCache(userId);
    }
    final cached = _cachedChats;
    if (before == null && !forceRefresh && cached != null) {
      return ChatPage(
        items: List.unmodifiable(cached),
        nextCursor: _nextCursor,
      );
    }

    final data = await _api.get(
      '/conversations',
      queryParameters: {'limit': '50', if (before != null) 'before': before},
    ) as Map<String, dynamic>;
    final rawItems = (data['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final chats = rawItems.map(_mapConversation).toList(growable: false);
    _nextCursor = data['next_cursor'] as String?;
    if (before == null || _cachedChats == null) {
      _cachedChats = chats;
      _persistedCursor = _nextCursor;
      _syncCursor = data['sync_cursor'] as String?;
    } else {
      final knownIds = _cachedChats!.map((chat) => chat.id).toSet();
      _cachedChats = [
        ..._cachedChats!,
        ...chats.where((chat) => !knownIds.contains(chat.id)),
      ];
    }
    unawaited(_persistCache());
    return ChatPage(items: List.unmodifiable(chats), nextCursor: _nextCursor);
  }

  Future<void> _loadPersistedCache(String userId) async {
    try {
      final raw = await _tokenStorage.readChatListCache(userId);
      if (raw == null) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final items = (decoded['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_chatFromJson)
          .toList(growable: false);
      _cachedChats = items;
      _nextCursor = decoded['next_cursor'] as String?;
      _persistedCursor = _nextCursor;
      _syncCursor = decoded['sync_cursor'] as String?;
    } catch (_) {
      _cachedChats = null;
      _nextCursor = null;
      _persistedCursor = null;
      _syncCursor = null;
    }
  }

  Future<void> _persistCache() async {
    final userId = _loadedCacheUserId;
    final chats = _cachedChats;
    if (userId == null || chats == null) return;
    try {
      await _tokenStorage.writeChatListCache(
        userId,
        jsonEncode({
          'next_cursor': _persistedCursor,
          'sync_cursor': _syncCursor,
          'items': chats.take(50).map(_chatToJson).toList(growable: false),
        }),
      );
    } catch (_) {
      // Cache persistence is best effort; the server remains authoritative.
    }
  }

  @override
  Future<List<ChatSummary>> syncChats() async {
    final initialCursor = _syncCursor;
    if (initialCursor == null) {
      final page = await getChats(forceRefresh: true);
      return page.items;
    }

    var cursor = initialCursor;
    final updates = <ChatSummary>[];
    while (true) {
      final data = await _api.get(
        '/conversations',
        queryParameters: {'limit': '100', 'after': cursor},
      ) as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(_mapConversation)
          .toList(growable: false);
      updates.addAll(items);
      final next = data['next_cursor'] as String?;
      if (next == null) {
        _syncCursor = data['sync_cursor'] as String? ?? cursor;
        break;
      }
      cursor = next;
    }

    if (updates.isNotEmpty) {
      final merged = <String, ChatSummary>{
        for (final chat in (_cachedChats ?? const <ChatSummary>[])) chat.id: chat,
      };
      for (final chat in updates) {
        merged[chat.id] = chat;
      }
      _cachedChats = merged.values.toList()
        ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
      unawaited(_persistCache());
    }
    return List.unmodifiable(updates);
  }

  Map<String, dynamic> _chatToJson(ChatSummary chat) => {
    'id': chat.id,
    'title': chat.title,
    'type': chat.type.name,
    'last_message': chat.lastMessage,
    'last_message_at': chat.lastMessageAt.toIso8601String(),
    'unread_count': chat.unreadCount,
    'is_online': chat.isOnline,
    'is_last_message_voice': chat.isLastMessageVoice,
    'member_count': chat.memberCount,
    'avatar_url': chat.avatarUrl,
    'last_message_id': chat.lastMessageId,
  };

  ChatSummary _chatFromJson(Map<String, dynamic> raw) {
    final typeName = raw['type'] as String?;
    final type = ChatType.values.firstWhere(
      (value) => value.name == typeName,
      orElse: () => ChatType.direct,
    );
    return ChatSummary(
      id: raw['id'] as String,
      title: raw['title'] as String? ?? AppStrings.directLabel,
      type: type,
      lastMessage: raw['last_message'] as String? ?? '',
      lastMessageAt:
          (DateTime.tryParse(raw['last_message_at'] as String? ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0))
              .toLocal(),
      unreadCount: (raw['unread_count'] as num?)?.toInt() ?? 0,
      isOnline: raw['is_online'] as bool? ?? false,
      isLastMessageVoice: raw['is_last_message_voice'] as bool? ?? false,
      memberCount: (raw['member_count'] as num?)?.toInt() ?? 2,
      avatarUrl: raw['avatar_url'] as String?,
      lastMessageId: raw['last_message_id'] as String?,
    );
  }

  ChatSummary _mapConversation(Map<String, dynamic> raw) {
    final kind = raw['kind'] == 'group' ? ChatType.group : ChatType.direct;
    final title = (raw['title'] as String?)?.trim();
    final peer = raw['other_user'] as Map<String, dynamic>?;
    final peerName = peer == null
        ? ''
        : '${peer['first_name'] ?? ''} ${peer['last_name'] ?? ''}'.trim();
    final resolvedTitle = title?.isNotEmpty == true
        ? title!
        : (kind == ChatType.direct
              ? (peerName.isNotEmpty
                    ? peerName
                    : '@${peer?['username'] ?? AppStrings.directLabel}')
              : AppStrings.groupLabel);
    final last = raw['last_message'] as Map<String, dynamic>?;
    final deleted = last?['deleted_at'] != null;
    final kindValue = last?['kind'] as String? ?? '';
    final isVoice = !deleted && (kindValue == 'voice' || kindValue == 'audio');
    final lastMessage = last == null
        ? AppStrings.noMessagesYet
        : deleted
        ? AppStrings.deletedMessageText
        : isVoice
        ? AppStrings.voiceMessagePreview
        : (last['body'] as String? ?? '');

    return ChatSummary(
      id: raw['id'] as String,
      title: resolvedTitle,
      type: kind,
      lastMessage: lastMessage,
      lastMessageAt:
          (DateTime.tryParse((last?['created_at'] as String?) ?? '') ??
                  (DateTime.tryParse((raw['updated_at'] as String?) ?? '') ??
                      DateTime.now()))
              .toLocal(),
      unreadCount: (raw['unread_count'] as num?)?.toInt() ?? 0,
      isOnline: (peer?['is_online'] as bool?) ?? false,
      memberCount: (raw['member_count'] as num?)?.toInt() ?? 2,
      isLastMessageVoice: isVoice,
      avatarUrl: peer?['avatar_url'] as String?,
      lastMessageId: last?['id'] as String?,
    );
  }

  @override
  void replaceCachedChats(List<ChatSummary> chats) {
    _cachedChats = List.unmodifiable(chats);
    unawaited(_persistCache());
  }

  @override
  Future<void> markAsRead(String chatId) async {
    final chats = _cachedChats;
    if (chats == null) return;
    final index = chats.indexWhere((chat) => chat.id == chatId);
    if (index == -1) return;
    final chat = chats[index];
    final messageId = chat.lastMessageId;
    if (messageId != null) {
      await _api.post(
        '/conversations/$chatId/read',
        body: {'message_id': messageId},
      );
    }
    final updated = [...chats];
    updated[index] = chat.copyWith(unreadCount: 0);
    _cachedChats = List.unmodifiable(updated);
    unawaited(_persistCache());
  }

  @override
  Future<List<UserProfile>> searchUsers(String query) async {
    final trimmed = query.trim().replaceFirst(RegExp(r'^@+'), '');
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
    final created = await _api.post(
      '/conversations',
      body: {'kind': 'direct', 'user_id': userId},
    ) as Map<String, dynamic>;
    final page = await getChats(forceRefresh: true);
    return page.items.firstWhere(
      (chat) => chat.id == created['id'],
      orElse: () => ChatSummary(
        id: created['id'] as String,
        title: AppStrings.directLabel,
        type: ChatType.direct,
        lastMessage: '',
        lastMessageAt: DateTime.now(),
        unreadCount: 0,
      ),
    );
  }

  @override
  Future<ChatSummary> createGroupChat({
    required String title,
    required List<String> memberIds,
  }) async {
    final created = await _api.post(
      '/conversations',
      body: {'kind': 'group', 'title': title.trim(), 'member_ids': memberIds},
    ) as Map<String, dynamic>;
    final page = await getChats(forceRefresh: true);
    return page.items.firstWhere(
      (chat) => chat.id == created['id'],
      orElse: () => ChatSummary(
        id: created['id'] as String,
        title: title.trim(),
        type: ChatType.group,
        lastMessage: '',
        lastMessageAt: DateTime.now(),
        unreadCount: 0,
        memberCount: memberIds.length + 1,
      ),
    );
  }
}
