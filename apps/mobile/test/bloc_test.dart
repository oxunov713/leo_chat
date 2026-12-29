import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leo_chat/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:leo_chat/features/auth/domain/entities/auth_provider_type.dart';
import 'package:leo_chat/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:leo_chat/features/auth/presentation/bloc/auth_event.dart';
import 'package:leo_chat/features/auth/presentation/bloc/auth_state.dart';
import 'package:leo_chat/features/chat_list/data/repositories/mock_chat_list_repository.dart';
import 'package:leo_chat/features/chat_list/domain/entities/chat_page.dart';
import 'package:leo_chat/features/chat_list/domain/entities/chat_summary.dart';
import 'package:leo_chat/features/chat_list/domain/entities/chat_type.dart';
import 'package:leo_chat/features/chat_list/presentation/bloc/chat_list_bloc.dart';
import 'package:leo_chat/features/chat_list/presentation/bloc/chat_list_event.dart';
import 'package:leo_chat/features/chat_list/presentation/bloc/chat_list_state.dart';
import 'package:leo_chat/features/conversation/data/repositories/mock_conversation_repository.dart';
import 'package:leo_chat/features/conversation/presentation/bloc/conversation_bloc.dart';
import 'package:leo_chat/features/conversation/presentation/bloc/conversation_event.dart';
import 'package:leo_chat/features/conversation/presentation/bloc/conversation_state.dart';
import 'package:leo_chat/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:leo_chat/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:leo_chat/features/profile/presentation/bloc/profile_event.dart';
import 'package:leo_chat/features/profile/presentation/bloc/profile_state.dart';

void main() {
  group('AuthBloc', () {
    blocTest<AuthBloc, AuthState>(
      'emits authenticated when valid email & password are submitted',
      build: () => AuthBloc(authRepository: MockAuthRepository()),
      act: (bloc) => bloc.add(
        const AuthSignInSubmitted(
          email: 'amir@leochat.uz',
          password: 'password123',
        ),
      ),
      wait: const Duration(milliseconds: 550),
      expect: () => [
        isA<AuthState>().having((s) => s.isSubmitting, 'isSubmitting', true),
        isA<AuthState>()
            .having((s) => s.status, 'status', AuthStatus.authenticated)
            .having((s) => s.isSubmitting, 'isSubmitting', false),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits errorMessage when unconfigured social provider is tapped',
      build: () => AuthBloc(authRepository: MockAuthRepository()),
      act: (bloc) =>
          bloc.add(const AuthProviderSignInRequested(AuthProviderType.google)),
      wait: const Duration(milliseconds: 400),
      expect: () => [
        isA<AuthState>().having((s) => s.isSubmitting, 'isSubmitting', true),
        isA<AuthState>()
            .having((s) => s.status, 'status', AuthStatus.unauthenticated)
            .having((s) => s.errorMessage, 'errorMessage', isNotNull),
      ],
    );
  });

  group('ChatListBloc', () {
    blocTest<ChatListBloc, ChatListState>(
      'loads chats and filters by search query',
      build: () => ChatListBloc(chatListRepository: MockChatListRepository()),
      act: (bloc) async {
        bloc.add(const ChatListLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 350));
        bloc.add(const ChatListSearchChanged('Madina'));
      },
      wait: const Duration(milliseconds: 400),
      verify: (bloc) {
        expect(bloc.state.status, ChatListStatus.loaded);
        expect(bloc.state.filteredChats.length, 1);
        expect(bloc.state.filteredChats.first.title, 'Madina Alimova');
      },
    );

    blocTest<ChatListBloc, ChatListState>(
      'loads the next chat page and appends without duplicates',
      build: () => ChatListBloc(chatListRepository: _PaginatedChatRepository()),
      act: (bloc) async {
        bloc.add(const ChatListLoadRequested());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const ChatListLoadMoreRequested());
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.allChats.map((chat) => chat.id), [
          'chat_a',
          'chat_b',
        ]);
        expect(bloc.state.hasMoreChats, isFalse);
        expect(bloc.state.isLoadingMore, isFalse);
      },
    );
  });

  group('ConversationBloc', () {
    blocTest<ConversationBloc, ConversationState>(
      'loads messages and sends a new text message',
      build: () => ConversationBloc(
        conversationRepository: MockConversationRepository(),
      ),
      act: (bloc) async {
        bloc.add(
          const ConversationLoadRequested(chatId: 'chat_1', isGroup: false),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
        bloc.add(const ConversationTextSent('Salom!'));
      },
      wait: const Duration(milliseconds: 600),
      verify: (bloc) {
        expect(bloc.state.status, ConversationStatus.loaded);
        expect(bloc.state.messages.last.text, 'Salom!');
      },
    );

    blocTest<ConversationBloc, ConversationState>(
      'uploads a recorded voice message through the repository',
      build: () => ConversationBloc(
        conversationRepository: MockConversationRepository(),
      ),
      act: (bloc) async {
        bloc.add(const VoiceRecordStarted());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const VoiceRecordTicked(4));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(
          VoiceRecordSent(
            audioBytes: Uint8List.fromList([1, 2, 3]),
            fileName: 'voice.wav',
          ),
        );
      },
      wait: const Duration(milliseconds: 300),
      verify: (bloc) {
        expect(bloc.state.messages, hasLength(1));
        expect(bloc.state.messages.single.isVoice, isTrue);
        expect(bloc.state.messages.single.voiceDurationSeconds, 4);
        expect(bloc.state.isSending, isFalse);
      },
    );
  });

  group('ProfileBloc', () {
    blocTest<ProfileBloc, ProfileState>(
      'saves editable profile fields',
      build: () => ProfileBloc(profileRepository: MockProfileRepository()),
      act: (bloc) => bloc.add(
        const ProfileUpdateSubmitted(
          firstName: 'Amir',
          lastName: 'Karimov',
          username: 'amir_new',
          bio: 'Flutter developer',
        ),
      ),
      wait: const Duration(milliseconds: 450),
      verify: (bloc) {
        expect(bloc.state.profile?.username, 'amir_new');
        expect(bloc.state.saveSuccess, isTrue);
      },
    );
  });
}

class _PaginatedChatRepository extends MockChatListRepository {
  static final _first = ChatSummary(
    id: 'chat_a',
    title: 'First',
    type: ChatType.direct,
    lastMessage: 'First message',
    lastMessageAt: DateTime.utc(2026, 1, 1),
    unreadCount: 0,
  );
  static final _second = ChatSummary(
    id: 'chat_b',
    title: 'Second',
    type: ChatType.direct,
    lastMessage: 'Second message',
    lastMessageAt: DateTime.utc(2026, 1, 2),
    unreadCount: 0,
  );

  @override
  Future<ChatPage> getChats({bool forceRefresh = false, String? before}) async {
    if (before == null) {
      return ChatPage(items: [_first], nextCursor: 'next-page');
    }
    return ChatPage(items: [_second], nextCursor: null);
  }
}
