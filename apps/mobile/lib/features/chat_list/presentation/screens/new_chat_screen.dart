import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_avatar.dart';
import '../../../../core/widgets/ios_button.dart';
import '../../../../core/widgets/ios_empty_state.dart';
import '../../../../core/widgets/ios_loading_state.dart';
import '../../../../core/widgets/ios_text_field.dart';
import '../../../conversation/presentation/screens/conversation_screen.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../bloc/chat_list_bloc.dart';
import '../bloc/chat_list_event.dart';

/// Screen for searching users (`GET /api/v1/users/search`) and creating a
/// direct or group conversation (`POST /api/v1/conversations`).
class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  final _searchController = TextEditingController();
  final _groupTitleController = TextEditingController();
  final List<UserProfile> _selectedUsers = [];

  List<UserProfile> _results = const [];
  bool _isSearching = false;
  bool _isCreating = false;
  bool _isGroupMode = false;
  String? _error;

  @override
  void dispose() {
    _searchController.dispose();
    _groupTitleController.dispose();
    super.dispose();
  }

  Future<void> _onSearchChanged(String query) async {
    final trimmed = query.trim().replaceFirst(RegExp(r'^@+'), '');
    if (trimmed.length < 2) {
      setState(() {
        _results = const [];
        _error = null;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _error = null;
    });

    try {
      final users = await ServiceLocator.chatListRepository.searchUsers(trimmed);
      if (!mounted) return;
      setState(() {
        _results = users;
        _isSearching = false;
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSearching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = AppStrings.unknownError;
        _isSearching = false;
      });
    }
  }

  Future<void> _startDirectChat(UserProfile user) async {
    setState(() {
      _isCreating = true;
      _error = null;
    });
    try {
      final chat =
          await ServiceLocator.chatListRepository.createDirectChat(user.id);
      if (!mounted) return;
      context.read<ChatListBloc>().add(const ChatListLoadRequested());
      Navigator.of(context).pushReplacement(
        CupertinoPageRoute<void>(
          builder: (_) => ConversationScreen(chat: chat),
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isCreating = false;
      });
    }
  }

  Future<void> _createGroup() async {
    final title = _groupTitleController.text.trim();
    if (title.isEmpty || _selectedUsers.isEmpty) {
      setState(() => _error = 'Guruh nomi va kamida bitta a’zo tanlang.');
      return;
    }
    setState(() {
      _isCreating = true;
      _error = null;
    });
    try {
      final chat = await ServiceLocator.chatListRepository.createGroupChat(
        title: title,
        memberIds: _selectedUsers.map((u) => u.id).toList(),
      );
      if (!mounted) return;
      context.read<ChatListBloc>().add(const ChatListLoadRequested());
      Navigator.of(context).pushReplacement(
        CupertinoPageRoute<void>(
          builder: (_) => ConversationScreen(chat: chat),
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isCreating = false;
      });
    }
  }

  void _toggleUser(UserProfile user) {
    setState(() {
      final idx = _selectedUsers.indexWhere((u) => u.id == user.id);
      if (idx == -1) {
        _selectedUsers.add(user);
      } else {
        _selectedUsers.removeAt(idx);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        middle: Text(_isGroupMode ? 'Yangi guruh' : 'Yangi suhbat'),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _isCreating ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _isCreating
              ? null
              : () => setState(() {
                    _isGroupMode = !_isGroupMode;
                    _selectedUsers.clear();
                    _error = null;
                  }),
          child: Text(_isGroupMode ? AppStrings.directLabel : AppStrings.groupLabel),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              color: surface,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  if (_isGroupMode) ...[
                    IosTextField(
                      controller: _groupTitleController,
                      label: 'Guruh nomi',
                      placeholder: 'Masalan, Jamoa',
                      enabled: !_isCreating,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  CupertinoSearchTextField(
                    controller: _searchController,
                    placeholder: 'Username yoki ism bo‘yicha qidirish (kamida 2 belgi)',
                    onChanged: _onSearchChanged,
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  _error!,
                  style: AppTypography.footnote.copyWith(color: destructive),
                ),
              ),
            if (_isGroupMode && _selectedUsers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: IosButton(
                  label: 'Guruh yaratish (${_selectedUsers.length})',
                  isLoading: _isCreating,
                  onPressed: _isCreating ? null : _createGroup,
                ),
              ),
            Expanded(
              child: _isSearching || _isCreating
                  ? const IosLoadingState()
                  : _results.isEmpty
                      ? const IosEmptyState(
                          icon: CupertinoIcons.person_2,
                          title: 'Foydalanuvchi qidiring',
                          subtitle: 'Kamida 2 ta belgi kiriting.',
                        )
                      : ListView(
                          children: [
                            CupertinoListSection.insetGrouped(
                              children: _results.map((user) {
                                final isSelected = _selectedUsers
                                    .any((u) => u.id == user.id);
                                return CupertinoListTile(
                                  leading: IosAvatar(
                                    name: user.fullName,
                                    size: 40,
                                  ),
                                  title: Text(user.fullName),
                                  subtitle: Text('@${user.username}'),
                                  trailing: _isGroupMode
                                      ? Icon(
                                          isSelected
                                              ? CupertinoIcons
                                                  .checkmark_circle_fill
                                              : CupertinoIcons.circle,
                                          color: primary,
                                        )
                                      : const CupertinoListTileChevron(),
                                  onTap: () => _isGroupMode
                                      ? _toggleUser(user)
                                      : _startDirectChat(user),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
