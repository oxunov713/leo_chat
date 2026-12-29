import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/chat_summary.dart';
import '../../domain/repositories/chat_list_repository.dart';
import 'chat_list_event.dart';
import 'chat_list_state.dart';

class ChatListBloc extends Bloc<ChatListEvent, ChatListState> {
  ChatListBloc({
    required ChatListRepository chatListRepository,
    RealtimeService? realtimeService,
    TokenStorage? tokenStorage,
  }) : _chatListRepository = chatListRepository,
       _realtimeService = realtimeService,
       _tokenStorage = tokenStorage,
       super(const ChatListState()) {
    on<ChatListLoadRequested>(_onLoadRequested);
    on<ChatListLoadMoreRequested>(_onLoadMoreRequested);
    on<ChatListSearchChanged>(_onSearchChanged);
    on<ChatListMarkedAsRead>(_onMarkedAsRead);
    on<ChatListRealtimeEventReceived>(_onRealtimeEvent);
    _realtimeSub = realtimeService?.events.listen((payload) {
      add(ChatListRealtimeEventReceived(payload));
    });
  }

  final ChatListRepository _chatListRepository;
  final RealtimeService? _realtimeService;
  final TokenStorage? _tokenStorage;
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;
  final Set<String> _subscribedChatIds = {};
  static const String _realtimeOwner = 'chat-list';

  Future<void> _onLoadRequested(
    ChatListLoadRequested event,
    Emitter<ChatListState> emit,
  ) async {
    if (state.allChats.isEmpty) {
      emit(state.copyWith(status: ChatListStatus.loading, clearError: true));
    }
    try {
      final page = await _chatListRepository.getChats(
        forceRefresh: event.forceRefresh,
      );
      _syncRealtimeSubscriptions(page.items);
      emit(
        state.copyWith(
          status: ChatListStatus.loaded,
          allChats: page.items,
          nextCursor: page.nextCursor,
          clearNextCursor: page.nextCursor == null,
          isLoadingMore: false,
        ),
      );
      if (!event.forceRefresh) {
        final updates = await _chatListRepository.syncChats();
        if (updates.isNotEmpty && !emit.isDone) {
          final merged = <String, ChatSummary>{
            for (final chat in page.items) chat.id: chat,
          };
          for (final chat in updates) {
            merged[chat.id] = chat;
          }
          final fresh = merged.values.toList()
            ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
          _syncRealtimeSubscriptions(fresh);
          _chatListRepository.replaceCachedChats(fresh);
          emit(state.copyWith(allChats: fresh));
        }
      }
    } on AppFailure catch (e) {
      emit(
        state.copyWith(status: ChatListStatus.failure, errorMessage: e.message),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: ChatListStatus.failure,
          errorMessage: AppStrings.unknownError,
        ),
      );
    }
  }

  Future<void> _onLoadMoreRequested(
    ChatListLoadMoreRequested event,
    Emitter<ChatListState> emit,
  ) async {
    final cursor = state.nextCursor;
    if (cursor == null || state.isLoadingMore) return;
    emit(state.copyWith(isLoadingMore: true));
    try {
      final page = await _chatListRepository.getChats(before: cursor);
      final knownIds = state.allChats.map((chat) => chat.id).toSet();
      final combined = [
        ...state.allChats,
        ...page.items.where((chat) => !knownIds.contains(chat.id)),
      ];
      _syncRealtimeSubscriptions(combined);
      _chatListRepository.replaceCachedChats(combined);
      emit(
        state.copyWith(
          status: ChatListStatus.loaded,
          allChats: combined,
          nextCursor: page.nextCursor,
          clearNextCursor: page.nextCursor == null,
          isLoadingMore: false,
          clearError: true,
        ),
      );
    } on AppFailure catch (e) {
      emit(state.copyWith(isLoadingMore: false, errorMessage: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: AppStrings.unknownError,
        ),
      );
    }
  }

  void _syncRealtimeSubscriptions(List<ChatSummary> chats) {
    final nextIds = chats.map((chat) => chat.id).toSet();
    for (final id in _subscribedChatIds.difference(nextIds).toList()) {
      _realtimeService?.unsubscribeConversation(id, owner: _realtimeOwner);
      _subscribedChatIds.remove(id);
    }
    for (final id in nextIds.difference(_subscribedChatIds)) {
      _realtimeService?.subscribeConversation(id, owner: _realtimeOwner);
      _subscribedChatIds.add(id);
    }
  }

  void _onSearchChanged(
    ChatListSearchChanged event,
    Emitter<ChatListState> emit,
  ) {
    emit(state.copyWith(searchQuery: event.query));
  }

  Future<void> _onMarkedAsRead(
    ChatListMarkedAsRead event,
    Emitter<ChatListState> emit,
  ) async {
    final updated = state.allChats
        .map((c) => c.id == event.chatId ? c.copyWith(unreadCount: 0) : c)
        .toList();
    _chatListRepository.replaceCachedChats(updated);
    emit(state.copyWith(allChats: updated));
    try {
      await _chatListRepository.markAsRead(event.chatId);
    } catch (_) {
      // The open conversation will retry advancing its read cursor.
    }
  }

  Future<void> _onRealtimeEvent(
    ChatListRealtimeEventReceived event,
    Emitter<ChatListState> emit,
  ) async {
    final payload = event.payload;
    final type = payload['type'] as String?;
    if (type == 'connection.restored') {
      if (state.allChats.isEmpty) return;
      try {
        final updates = await _chatListRepository.syncChats();
        if (updates.isEmpty || emit.isDone) return;
        final merged = <String, ChatSummary>{
          for (final chat in state.allChats) chat.id: chat,
        };
        for (final chat in updates) {
          merged[chat.id] = chat;
        }
        final chats = merged.values.toList()
          ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
        _syncRealtimeSubscriptions(chats);
        _chatListRepository.replaceCachedChats(chats);
        emit(state.copyWith(allChats: chats));
      } catch (_) {
        // Keep the cached list; a later reconnect or manual refresh will retry.
      }
      return;
    }
    final chatId = payload['conversation_id'] as String?;
    if (chatId == null) return;
    final index = state.allChats.indexWhere((chat) => chat.id == chatId);
    if (index == -1) {
      if (type == 'message.created') {
        try {
          final updates = await _chatListRepository.syncChats();
          if (updates.isEmpty || emit.isDone) return;
          final merged = <String, ChatSummary>{
            for (final chat in state.allChats) chat.id: chat,
          };
          for (final chat in updates) {
            merged[chat.id] = chat;
          }
          final chats = merged.values.toList()
            ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
          _syncRealtimeSubscriptions(chats);
          _chatListRepository.replaceCachedChats(chats);
          emit(state.copyWith(allChats: chats));
        } catch (_) {}
      }
      return;
    }

    final chats = [...state.allChats];
    final chat = chats[index];
    if (type == 'message.read') {
      final currentUserId = await _tokenStorage?.getUserId();
      if (currentUserId != null && payload['user_id'] == currentUserId) {
        chats[index] = chat.copyWith(unreadCount: 0);
      }
    } else if (type == 'message.created') {
      final message = payload['message'] as Map<String, dynamic>?;
      if (message == null) return;
      final createdAt = DateTime.tryParse(
        message['created_at'] as String? ?? '',
      )?.toLocal();
      final kind = message['kind'] as String? ?? 'text';
      final deleted =
          message['deleted_at'] != null || message['is_deleted'] == true;
      final voice = !deleted && (kind == 'voice' || kind == 'audio');
      final body = message['body'] as String?;
      final sender = message['sender'] as Map<String, dynamic>?;
      final senderId =
          (message['sender_id'] as String?) ?? (sender?['id'] as String?);
      final currentUserId = await _tokenStorage?.getUserId();
      chats[index] = chat.copyWith(
        lastMessage: deleted
            ? AppStrings.deletedMessageText
            : voice
            ? AppStrings.voiceMessagePreview
            : (body ?? ''),
        lastMessageAt: createdAt ?? DateTime.now(),
        lastMessageId: message['id'] as String?,
        isLastMessageVoice: voice,
        unreadCount:
            senderId != null &&
                currentUserId != null &&
                senderId != currentUserId
            ? chat.unreadCount + 1
            : chat.unreadCount,
      );
      chats.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    } else if (type == 'message.updated') {
      final message = payload['message'] as Map<String, dynamic>?;
      if (message == null || message['id'] != chat.lastMessageId) return;
      chats[index] = chat.copyWith(
        lastMessage: (message['body'] as String?) ?? chat.lastMessage,
      );
    } else if (type == 'message.deleted') {
      if (payload['message_id'] != chat.lastMessageId) return;
      chats[index] = chat.copyWith(
        lastMessage: AppStrings.deletedMessageText,
        isLastMessageVoice: false,
      );
    } else {
      return;
    }

    _chatListRepository.replaceCachedChats(chats);
    emit(state.copyWith(allChats: chats));
  }

  @override
  Future<void> close() async {
    await _realtimeSub?.cancel();
    _realtimeService?.unsubscribeOwner(_realtimeOwner);
    _subscribedChatIds.clear();
    return super.close();
  }
}
