import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_empty_state.dart';
import '../../../../core/widgets/ios_error_state.dart';
import '../../../../core/widgets/ios_loading_state.dart';
import '../../../call/domain/entities/call_types.dart';
import '../../../call/presentation/bloc/call_bloc.dart';
import '../../../call/presentation/bloc/call_event.dart';
import '../../../chat_list/domain/entities/chat_summary.dart';
import '../../domain/entities/message.dart';
import '../bloc/conversation_bloc.dart';
import '../bloc/conversation_event.dart';
import '../bloc/conversation_state.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_composer.dart';
import '../widgets/pinned_message_banner.dart';
import '../widgets/reply_preview_bar.dart';
import '../widgets/voice_recorder_bar.dart';
import 'forward_message_screen.dart';
import 'group_details_screen.dart';

class ConversationScreen extends StatelessWidget {
  const ConversationScreen({super.key, required this.chat});

  final ChatSummary chat;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ConversationBloc(
        conversationRepository: ServiceLocator.conversationRepository,
        realtimeService: ServiceLocator.realtimeService,
      )..add(ConversationLoadRequested(chatId: chat.id, isGroup: chat.isGroup)),
      child: _ConversationView(chat: chat),
    );
  }
}

class _ConversationView extends StatefulWidget {
  const _ConversationView({required this.chat});

  final ChatSummary chat;

  @override
  State<_ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<_ConversationView> {
  final _textController = TextEditingController();
  bool _hasText = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _showNotSupportedDialog(String title, String message) {
    showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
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

  void _sendText() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    context.read<ConversationBloc>().add(ConversationTextSent(text));
    _textController.clear();
    setState(() => _hasText = false);
  }

  void _showMessageActions(Message message) {
    final bloc = context.read<ConversationBloc>();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              bloc.add(ConversationReplySelected(message));
            },
            child: const Text(AppStrings.reply),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => ForwardMessageScreen(
                    onSelectChatId: (targetChatId) {
                      bloc.add(ConversationForwarded(
                        message: message,
                        targetChatId: targetChatId,
                      ));
                    },
                  ),
                ),
              );
            },
            child: const Text(AppStrings.forward),
          ),
          if (message.isMine && !message.isVoice)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                _textController.text = message.text;
                setState(() => _hasText = true);
                bloc.add(ConversationEditSelected(message));
              },
              child: const Text(AppStrings.edit),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              bloc.add(ConversationPinToggled(message.id));
            },
            child: Text(
              message.isPinned ? AppStrings.unpin : AppStrings.pin,
            ),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              bloc.add(ConversationDeletedForMe(message.id));
            },
            child: const Text(AppStrings.deleteForMe),
          ),
          if (message.isMine)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                Navigator.of(sheetContext).pop();
                bloc.add(ConversationDeletedForEveryone(message.id));
              },
              child: const Text(AppStrings.deleteForEveryone),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: const Text(AppStrings.cancel),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        previousPageTitle: AppStrings.tabChats,
        middle: GestureDetector(
          onTap: widget.chat.isGroup
              ? () {
                  final members =
                      context.read<ConversationBloc>().state.members;
                  Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => GroupDetailsScreen(
                        groupTitle: widget.chat.title,
                        members: members,
                      ),
                    ),
                  );
                }
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.chat.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headline.copyWith(color: label),
              ),
              Text(
                widget.chat.isGroup
                    ? '${widget.chat.memberCount} ${AppStrings.memberRole.toLowerCase()}'
                    : (widget.chat.isOnline
                        ? AppStrings.onlineStatus
                        : AppStrings.offlineStatus),
                style: AppTypography.caption.copyWith(color: secondaryLabel),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(32, 32),
              onPressed: () {
                if (!AppConfig.useMockData) {
                  _showNotSupportedDialog(
                    AppStrings.audioCall,
                    'Audio qo‘ng‘iroqlar uchun Agora RTC SDK va server kalitlari hali sozlanmagan.',
                  );
                  return;
                }
                context.read<CallBloc>().add(
                      OutgoingCallStarted(
                        peerName: widget.chat.title,
                        type: CallType.audio,
                      ),
                    );
              },
              child: const Icon(CupertinoIcons.phone, size: 21),
            ),
            const SizedBox(width: 4),
            CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(32, 32),
              onPressed: () {
                if (!AppConfig.useMockData) {
                  _showNotSupportedDialog(
                    AppStrings.videoCall,
                    'Video qo‘ng‘iroqlar uchun Agora RTC SDK va server kalitlari hali sozlanmagan.',
                  );
                  return;
                }
                context.read<CallBloc>().add(
                      OutgoingCallStarted(
                        peerName: widget.chat.title,
                        type: CallType.video,
                      ),
                    );
              },
              child: const Icon(CupertinoIcons.videocam, size: 23),
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: BlocBuilder<ConversationBloc, ConversationState>(
          builder: (context, state) {
            if (state.status == ConversationStatus.loading) {
              return const IosLoadingState();
            }
            if (state.status == ConversationStatus.failure) {
              return IosErrorState(
                message: state.errorMessage ?? AppStrings.unknownError,
                onRetry: () => context.read<ConversationBloc>().add(
                      ConversationLoadRequested(
                        chatId: widget.chat.id,
                        isGroup: widget.chat.isGroup,
                      ),
                    ),
              );
            }

            final pinned = state.pinnedMessage;
            return Column(
              children: [
                if (pinned != null)
                  PinnedMessageBanner(
                    message: pinned,
                    onUnpin: () => context
                        .read<ConversationBloc>()
                        .add(ConversationPinToggled(pinned.id)),
                  ),
                Expanded(
                  child: state.messages.isEmpty
                      ? const IosEmptyState(
                          icon: CupertinoIcons.chat_bubble_text,
                          title: AppStrings.emptyConversationTitle,
                          subtitle: AppStrings.emptyConversationSubtitle,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: state.messages.length,
                          itemBuilder: (context, index) {
                            final msg = state.messages[index];
                            return MessageBubble(
                              message: msg,
                              showSenderName: widget.chat.isGroup,
                              isPlayingVoice: state.playingMessageId == msg.id,
                              playbackProgress: state.playingMessageId == msg.id
                                  ? state.playbackProgress
                                  : 0.0,
                              onToggleVoicePlay: () => context
                                  .read<ConversationBloc>()
                                  .add(VoicePlayToggled(msg.id)),
                              onLongPress: () => _showMessageActions(msg),
                            );
                          },
                        ),
                ),
                ReplyPreviewBar(
                  replyTo: state.replyTo,
                  editingMessage: state.editingMessage,
                  onClear: () {
                    if (state.editingMessage != null) {
                      _textController.clear();
                      setState(() => _hasText = false);
                      context
                          .read<ConversationBloc>()
                          .add(const ConversationEditSelected(null));
                    } else {
                      context
                          .read<ConversationBloc>()
                          .add(const ConversationReplySelected(null));
                    }
                  },
                ),
                if (state.isRecordingVoice)
                  VoiceRecorderBar(
                    seconds: state.recordingSeconds,
                    onCancel: () => context
                        .read<ConversationBloc>()
                        .add(const VoiceRecordCancelled()),
                    onSend: () => context
                        .read<ConversationBloc>()
                        .add(const VoiceRecordSent()),
                  )
                else
                  MessageComposer(
                    controller: _textController,
                    hasText: _hasText,
                    isSending: state.isSending,
                    onChanged: (value) {
                      final nonEmpty = value.trim().isNotEmpty;
                      if (nonEmpty != _hasText) {
                        setState(() => _hasText = nonEmpty);
                      }
                    },
                    onSendText: _sendText,
                    onStartVoiceRecord: () {
                      if (!AppConfig.useMockData) {
                        _showNotSupportedDialog(
                          AppStrings.voiceMessagePreview,
                          'Ovozli xabar yozish va audio yuklash funksiyasi ilovada hali ulanmagan.',
                        );
                        return;
                      }
                      context
                          .read<ConversationBloc>()
                          .add(const VoiceRecordStarted());
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
