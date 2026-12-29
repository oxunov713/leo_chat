import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/ios_empty_state.dart';
import '../../../../core/widgets/ios_error_state.dart';
import '../../../../core/widgets/ios_loading_state.dart';
import '../../../conversation/presentation/screens/conversation_screen.dart';
import '../../domain/entities/chat_type.dart';
import '../bloc/chat_list_bloc.dart';
import '../bloc/chat_list_event.dart';
import '../bloc/chat_list_state.dart';
import '../widgets/chat_list_tile.dart';
import 'new_chat_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _searchController = TextEditingController();
  ChatType _selectedType = ChatType.direct;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<ChatListBloc>();
    if (bloc.state.status == ChatListStatus.initial) {
      bloc.add(const ChatListLoadRequested());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final background = CupertinoDynamicColor.resolve(
      AppColors.background,
      context,
    );
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        middle: const Text(AppStrings.chatsTitle),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () {
            Navigator.of(context).push(
              CupertinoPageRoute<void>(
                fullscreenDialog: true,
                builder: (_) => const NewChatScreen(),
              ),
            );
          },
          child: const Icon(CupertinoIcons.square_pencil),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              color: surface,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: CupertinoSearchTextField(
                controller: _searchController,
                placeholder: AppStrings.searchChatsPlaceholder,
                onChanged: (query) {
                  context.read<ChatListBloc>().add(
                    ChatListSearchChanged(query),
                  );
                },
              ),
            ),
            BlocBuilder<ChatListBloc, ChatListState>(
              buildWhen: (previous, current) =>
                  previous.allChats != current.allChats,
              builder: (context, state) {
                final directUnread = state.allChats
                    .where((c) => c.type == ChatType.direct)
                    .fold<int>(0, (sum, c) => sum + c.unreadCount);
                final groupUnread = state.allChats
                    .where((c) => c.type == ChatType.group)
                    .fold<int>(0, (sum, c) => sum + c.unreadCount);
                return Container(
                  width: double.infinity,
                  color: surface,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: CupertinoSlidingSegmentedControl<ChatType>(
                    groupValue: _selectedType,
                    onValueChanged: (value) {
                      if (value == null) return;
                      setState(() => _selectedType = value);
                    },
                    children: {
                      ChatType.direct: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          directUnread > 0
                              ? '${AppStrings.directLabel} ($directUnread)'
                              : AppStrings.directLabel,
                        ),
                      ),
                      ChatType.group: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          groupUnread > 0
                              ? '${AppStrings.groupsLabel} ($groupUnread)'
                              : AppStrings.groupsLabel,
                        ),
                      ),
                    },
                  ),
                );
              },
            ),
            Expanded(
              child: BlocBuilder<ChatListBloc, ChatListState>(
                builder: (context, state) {
                  if (state.status == ChatListStatus.loading &&
                      state.allChats.isEmpty) {
                    return const IosLoadingState();
                  }
                  if (state.status == ChatListStatus.failure &&
                      state.allChats.isEmpty) {
                    return IosErrorState(
                      message: state.errorMessage ?? AppStrings.unknownError,
                      onRetry: () => context.read<ChatListBloc>().add(
                        const ChatListLoadRequested(forceRefresh: true),
                      ),
                    );
                  }

                  final chats = state.filteredChats
                      .where((chat) => chat.type == _selectedType)
                      .toList(growable: false);
                  if (chats.isEmpty) {
                    final isSearching = state.searchQuery.trim().isNotEmpty;
                    return IosEmptyState(
                      icon: isSearching
                          ? CupertinoIcons.search
                          : (_selectedType == ChatType.group
                              ? CupertinoIcons.group
                              : CupertinoIcons.chat_bubble_2),
                      title: isSearching
                          ? AppStrings.noSearchResultsTitle
                          : (_selectedType == ChatType.group
                              ? AppStrings.noGroupChatsTitle
                              : AppStrings.noDirectChatsTitle),
                      subtitle: isSearching
                          ? AppStrings.noSearchResultsSubtitle
                          : AppStrings.noChatsSubtitle,
                    );
                  }

                  return CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      CupertinoSliverRefreshControl(
                        onRefresh: () async {
                          final bloc = context.read<ChatListBloc>();
                          bloc.add(
                            const ChatListLoadRequested(forceRefresh: true),
                          );
                          await bloc.stream
                              .firstWhere(
                                (s) => s.status != ChatListStatus.loading,
                              )
                              .timeout(
                                const Duration(seconds: 5),
                                onTimeout: () => bloc.state,
                              );
                        },
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            if (index >= chats.length - 8 &&
                                state.hasMoreChats &&
                                !state.isLoadingMore) {
                              context.read<ChatListBloc>().add(
                                const ChatListLoadMoreRequested(),
                              );
                            }
                            if (index == chats.length) {
                              return const Padding(
                                padding: EdgeInsets.all(AppSpacing.md),
                                child: Center(
                                  child: CupertinoActivityIndicator(),
                                ),
                              );
                            }
                            final chat = chats[index];
                            return ChatListTile(
                              chat: chat,
                              onTap: () {
                                context.read<ChatListBloc>().add(
                                  ChatListMarkedAsRead(chat.id),
                                );
                                Navigator.of(context).push(
                                  CupertinoPageRoute<void>(
                                    builder: (_) =>
                                        ConversationScreen(chat: chat),
                                  ),
                                );
                              },
                            );
                          },
                          childCount:
                              chats.length + (state.isLoadingMore ? 1 : 0),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
