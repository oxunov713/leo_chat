import 'dart:async';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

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
import '../../domain/entities/group_member.dart';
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
import 'peer_profile_screen.dart';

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
  final _voiceRecorder = AudioRecorder();
  final _voiceBytes = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _voiceStreamSubscription;
  bool _isVoiceRecorderActive = false;
  final _textController = TextEditingController();
  final _messagesScrollController = ScrollController();
  bool _hasText = false;
  bool _positionedAtLatestMessage = false;
  double? _extentBeforeOlderPage;

  String _directPresenceLabel(ConversationState state) {
    GroupMember? peer;
    for (final member in state.members) {
      if (!member.isCurrentUser) {
        peer = member;
        break;
      }
    }
    if (peer == null) {
      return widget.chat.isOnline
          ? AppStrings.onlineStatus
          : AppStrings.offlineStatus;
    }
    if (peer.isOnline) return AppStrings.onlineStatus;
    final lastSeen = peer.lastSeenAt;
    if (lastSeen == null) return AppStrings.offlineStatus;
    final minutes = DateTime.now().difference(lastSeen).inMinutes;
    if (minutes < 1) return 'hozirgina ko‘rindi';
    if (minutes < 60) return '$minutes daqiqa oldin ko‘rindi';
    final hours = minutes ~/ 60;
    if (hours < 24) return '$hours soat oldin ko‘rindi';
    return '${minutes ~/ 1440} kun oldin ko‘rindi';
  }

  @override
  void initState() {
    super.initState();
    _messagesScrollController.addListener(_onMessagesScroll);
  }

  @override
  void dispose() {
    _voiceStreamSubscription?.cancel();
    if (_isVoiceRecorderActive) _voiceRecorder.cancel();
    _voiceRecorder.dispose();
    _textController.dispose();
    _messagesScrollController
      ..removeListener(_onMessagesScroll)
      ..dispose();
    super.dispose();
  }

  Future<void> _startVoiceRecording() async {
    try {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) {
        _showNotSupportedDialog(
          AppStrings.errorTitle,
          'Mikrofonga ruxsat berilmadi.',
        );
        return;
      }
      _voiceBytes.clear();
      final stream = await _voiceRecorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      _isVoiceRecorderActive = true;
      _voiceStreamSubscription = stream.listen(_voiceBytes.add);
      if (mounted) {
        context.read<ConversationBloc>().add(const VoiceRecordStarted());
      }
    } catch (_) {
      if (mounted) {
        _showNotSupportedDialog(
          AppStrings.errorTitle,
          'Ovoz yozishni boshlab bo‘lmadi.',
        );
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    if (_isVoiceRecorderActive) await _voiceRecorder.cancel();
    _isVoiceRecorderActive = false;
    await _voiceStreamSubscription?.cancel();
    _voiceStreamSubscription = null;
    _voiceBytes.clear();
    if (mounted) {
      context.read<ConversationBloc>().add(const VoiceRecordCancelled());
    }
  }

  Future<void> _sendVoiceRecording() async {
    if (!_isVoiceRecorderActive) return;
    await _voiceRecorder.stop();
    _isVoiceRecorderActive = false;
    await _voiceStreamSubscription?.cancel();
    _voiceStreamSubscription = null;
    final pcm = _voiceBytes.takeBytes();
    final bytes = _wavBytes(pcm, sampleRate: 16000, channels: 1);
    if (!mounted || bytes.length <= 44) return;
    context.read<ConversationBloc>().add(
      VoiceRecordSent(audioBytes: bytes, fileName: 'voice.wav'),
    );
  }

  Uint8List _wavBytes(
    Uint8List pcm, {
    required int sampleRate,
    required int channels,
  }) {
    final out = BytesBuilder(copy: false);
    final header = ByteData(44);
    void tag(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        header.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    header.setUint32(4, 36 + pcm.length, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * channels * 2, Endian.little);
    header.setUint16(32, channels * 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    header.setUint32(40, pcm.length, Endian.little);
    out.add(header.buffer.asUint8List());
    out.add(pcm);
    return out.takeBytes();
  }

  void _onMessagesScroll() {
    if (!_messagesScrollController.hasClients) return;
    final position = _messagesScrollController.position;
    if (position.maxScrollExtent > 0 &&
        position.pixels <= 100 &&
        context.read<ConversationBloc>().state.hasOlderMessages) {
      context.read<ConversationBloc>().add(
        const ConversationLoadOlderRequested(),
      );
    }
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
                      bloc.add(
                        ConversationForwarded(
                          message: message,
                          targetChatId: targetChatId,
                        ),
                      );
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
            child: Text(message.isPinned ? AppStrings.unpin : AppStrings.pin),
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
    final background = CupertinoDynamicColor.resolve(
      AppColors.background,
      context,
    );
    final secondaryLabel = CupertinoDynamicColor.resolve(
      AppColors.secondaryLabel,
      context,
    );
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        previousPageTitle: AppStrings.tabChats,
        middle: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final members = context.read<ConversationBloc>().state.members;
            if (widget.chat.isGroup) {
              Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => GroupDetailsScreen(
                    groupTitle: widget.chat.title,
                    members: members,
                  ),
                ),
              );
            } else {
              final peer = members.where((m) => !m.isCurrentUser).firstOrNull;
              Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => PeerProfileScreen(
                    chatId: widget.chat.id,
                    displayName: widget.chat.title,
                    peer: peer,
                    avatarUrl: widget.chat.avatarUrl,
                  ),
                ),
              );
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      widget.chat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headline.copyWith(color: label),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 13,
                    color: secondaryLabel,
                  ),
                ],
              ),
              BlocBuilder<ConversationBloc, ConversationState>(
                bloc: context.read<ConversationBloc>(),
                buildWhen: (previous, current) =>
                    previous.members != current.members,
                builder: (context, state) => Text(
                  widget.chat.isGroup
                      ? '${widget.chat.memberCount} ${AppStrings.memberRole.toLowerCase()}'
                      : _directPresenceLabel(state),
                  style: AppTypography.caption.copyWith(color: secondaryLabel),
                ),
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
                context.read<CallBloc>().add(
                  OutgoingCallStarted(
                    peerName: widget.chat.title,
                    type: CallType.audio,
                    conversationId: widget.chat.id,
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
                context.read<CallBloc>().add(
                  OutgoingCallStarted(
                    peerName: widget.chat.title,
                    type: CallType.video,
                    conversationId: widget.chat.id,
                  ),
                );
              },
              child: const Icon(CupertinoIcons.videocam, size: 23),
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: BlocConsumer<ConversationBloc, ConversationState>(
          listener: (context, state) {
            if (state.isLoadingOlder &&
                _extentBeforeOlderPage == null &&
                _messagesScrollController.hasClients) {
              _extentBeforeOlderPage =
                  _messagesScrollController.position.maxScrollExtent;
            }
            if (state.status == ConversationStatus.loaded &&
                !_positionedAtLatestMessage &&
                state.messages.isNotEmpty &&
                _extentBeforeOlderPage == null) {
              _positionedAtLatestMessage = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_messagesScrollController.hasClients) {
                  _messagesScrollController.jumpTo(
                    _messagesScrollController.position.maxScrollExtent,
                  );
                }
              });
            }
            if (!state.isLoadingOlder && _extentBeforeOlderPage != null) {
              final oldExtent = _extentBeforeOlderPage!;
              _extentBeforeOlderPage = null;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!_messagesScrollController.hasClients) return;
                final position = _messagesScrollController.position;
                final offset =
                    position.pixels + (position.maxScrollExtent - oldExtent);
                _messagesScrollController.jumpTo(
                  offset.clamp(0, position.maxScrollExtent).toDouble(),
                );
              });
            }
          },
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
                    onUnpin: () => context.read<ConversationBloc>().add(
                      ConversationPinToggled(pinned.id),
                    ),
                  ),
                Expanded(
                  child: state.messages.isEmpty
                      ? const IosEmptyState(
                          icon: CupertinoIcons.chat_bubble_text,
                          title: AppStrings.emptyConversationTitle,
                          subtitle: AppStrings.emptyConversationSubtitle,
                        )
                      : ListView.builder(
                          controller: _messagesScrollController,
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount:
                              state.messages.length +
                              (state.isLoadingOlder ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (state.isLoadingOlder && index == 0) {
                              return const Padding(
                                padding: EdgeInsets.all(AppSpacing.sm),
                                child: Center(
                                  child: CupertinoActivityIndicator(),
                                ),
                              );
                            }
                            final messageIndex =
                                index - (state.isLoadingOlder ? 1 : 0);
                            final msg = state.messages[messageIndex];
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
                      context.read<ConversationBloc>().add(
                        const ConversationEditSelected(null),
                      );
                    } else {
                      context.read<ConversationBloc>().add(
                        const ConversationReplySelected(null),
                      );
                    }
                  },
                ),
                if (state.isRecordingVoice)
                  VoiceRecorderBar(
                    seconds: state.recordingSeconds,
                    onCancel: _cancelVoiceRecording,
                    onSend: _sendVoiceRecording,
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
                      _startVoiceRecording();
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
