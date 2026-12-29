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
import '../../../call/domain/entities/call_types.dart';
import '../../../call/presentation/bloc/call_bloc.dart';
import '../../../call/presentation/bloc/call_event.dart';
import '../../../chat_list/presentation/bloc/chat_list_bloc.dart';
import '../../../chat_list/presentation/bloc/chat_list_event.dart';
import '../../domain/entities/group_member.dart';
import 'conversation_screen.dart';

/// Displays another user's public profile details.
class PeerProfileScreen extends StatefulWidget {
  const PeerProfileScreen({
    super.key,
    this.chatId,
    required this.displayName,
    this.peer,
    this.avatarUrl,
  });

  final String? chatId;
  final String displayName;
  final GroupMember? peer;
  final String? avatarUrl;

  @override
  State<PeerProfileScreen> createState() => _PeerProfileScreenState();
}

class _PeerProfileScreenState extends State<PeerProfileScreen> {
  bool _isOpeningChat = false;

  String _statusText() {
    final current = widget.peer;
    if (current == null) return AppStrings.directLabel;
    if (current.isOnline) return AppStrings.onlineStatus;
    final seen = current.lastSeenAt?.toLocal();
    if (seen == null) return AppStrings.offlineStatus;
    final hh = seen.hour.toString().padLeft(2, '0');
    final mm = seen.minute.toString().padLeft(2, '0');
    return '${AppStrings.offlineStatus} ($hh:$mm)';
  }

  Future<void> _openDirectChat() async {
    final peer = widget.peer;
    if (peer == null || _isOpeningChat) return;
    setState(() => _isOpeningChat = true);
    try {
      final chat =
          await ServiceLocator.chatListRepository.createDirectChat(peer.id);
      if (!mounted) return;
      context.read<ChatListBloc>().add(const ChatListLoadRequested());
      Navigator.of(context).pushReplacement(
        CupertinoPageRoute<void>(
          builder: (_) => ConversationScreen(chat: chat),
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _isOpeningChat = false);
      showCupertinoDialog<void>(
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: const Text(AppStrings.errorTitle),
          content: Text(e.message),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(AppStrings.ok),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final peer = widget.peer;
    final name = (peer?.fullName.isNotEmpty == true)
        ? peer!.fullName
        : widget.displayName;
    final username = peer?.username ?? '';
    final bio = peer?.bio.trim() ?? '';

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: const CupertinoNavigationBar(
        middle: Text(AppStrings.profileTitle),
        previousPageTitle: AppStrings.back,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const SizedBox(height: AppSpacing.md),
            Center(
              child: IosAvatar(
                name: name,
                imageUrl: widget.avatarUrl,
                size: 96,
                isOnline: peer?.isOnline ?? false,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              name,
              textAlign: TextAlign.center,
              style: AppTypography.title2.copyWith(color: label),
            ),
            const SizedBox(height: 4),
            Text(
              _statusText(),
              textAlign: TextAlign.center,
              style: AppTypography.subheadline.copyWith(color: secondaryLabel),
            ),
            const SizedBox(height: AppSpacing.lg),
            CupertinoListSection.insetGrouped(
              children: [
                if (username.isNotEmpty)
                  CupertinoListTile(
                    title: const Text(AppStrings.usernameLabel),
                    additionalInfo: Text('@$username'),
                  ),
                CupertinoListTile(
                  title: const Text(AppStrings.bioLabel),
                  subtitle: Text(
                    bio.isNotEmpty ? bio : AppStrings.profileEmptyBio,
                  ),
                ),
                CupertinoListTile(
                  title: const Text('Suhbat turi'),
                  additionalInfo: const Text(AppStrings.directLabel),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (widget.chatId != null)
              Row(
                children: [
                  Expanded(
                    child: IosButton(
                      label: AppStrings.audioCall,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.read<CallBloc>().add(
                              OutgoingCallStarted(
                                peerName: name,
                                type: CallType.audio,
                                conversationId: widget.chatId,
                              ),
                            );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: IosButton(
                      label: AppStrings.videoCall,
                      variant: IosButtonVariant.secondary,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.read<CallBloc>().add(
                              OutgoingCallStarted(
                                peerName: name,
                                type: CallType.video,
                                conversationId: widget.chatId,
                              ),
                            );
                      },
                    ),
                  ),
                ],
              )
            else if (peer != null)
              IosButton(
                label: 'Xabar yozish',
                isLoading: _isOpeningChat,
                onPressed: _isOpeningChat ? null : _openDirectChat,
              ),
          ],
        ),
      ),
    );
  }
}
