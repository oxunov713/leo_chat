import 'package:equatable/equatable.dart';

sealed class ChatListEvent extends Equatable {
  const ChatListEvent();

  @override
  List<Object?> get props => [];
}

final class ChatListLoadRequested extends ChatListEvent {
  const ChatListLoadRequested({this.forceRefresh = false});

  final bool forceRefresh;

  @override
  List<Object?> get props => [forceRefresh];
}

final class ChatListLoadMoreRequested extends ChatListEvent {
  const ChatListLoadMoreRequested();
}

final class ChatListRealtimeEventReceived extends ChatListEvent {
  const ChatListRealtimeEventReceived(this.payload);

  final Map<String, dynamic> payload;

  @override
  List<Object?> get props => [payload];
}

final class ChatListSearchChanged extends ChatListEvent {
  const ChatListSearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class ChatListMarkedAsRead extends ChatListEvent {
  const ChatListMarkedAsRead(this.chatId);

  final String chatId;

  @override
  List<Object?> get props => [chatId];
}
