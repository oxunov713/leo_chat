import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../domain/repositories/chat_list_repository.dart';
import 'chat_list_event.dart';
import 'chat_list_state.dart';

class ChatListBloc extends Bloc<ChatListEvent, ChatListState> {
  ChatListBloc({required this._chatListRepository}) : super(const ChatListState()) {
    on<ChatListLoadRequested>(_onLoadRequested);
    on<ChatListSearchChanged>(_onSearchChanged);
    on<ChatListMarkedAsRead>(_onMarkedAsRead);
  }

  final ChatListRepository _chatListRepository;

  Future<void> _onLoadRequested(
    ChatListLoadRequested event,
    Emitter<ChatListState> emit,
  ) async {
    emit(state.copyWith(status: ChatListStatus.loading, clearError: true));
    try {
      final chats = await _chatListRepository.getChats();
      emit(state.copyWith(
        status: ChatListStatus.loaded,
        allChats: chats,
      ));
    } on AppFailure catch (e) {
      emit(state.copyWith(
        status: ChatListStatus.failure,
        errorMessage: e.message,
      ));
    } catch (_) {
      emit(state.copyWith(
        status: ChatListStatus.failure,
        errorMessage: AppStrings.unknownError,
      ));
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
    await _chatListRepository.markAsRead(event.chatId);
    final updated = state.allChats
        .map((c) => c.id == event.chatId ? c.copyWith(unreadCount: 0) : c)
        .toList();
    emit(state.copyWith(allChats: updated));
  }
}
