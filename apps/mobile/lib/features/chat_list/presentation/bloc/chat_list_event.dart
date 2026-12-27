import 'package:equatable/equatable.dart';

sealed class ChatListEvent extends Equatable {
  const ChatListEvent();

  @override
  List<Object?> get props => [];
}

final class ChatListLoadRequested extends ChatListEvent {
  const ChatListLoadRequested();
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
