import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/message.dart';
import '../../domain/entities/message_status.dart';
import 'voice_message_bubble.dart';

/// iOS-style message bubble supporting text, voice, reply, forward, edit,
/// pin, deleted-for-everyone, and read/unread indicators.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.showSenderName,
    required this.isPlayingVoice,
    required this.playbackProgress,
    required this.onToggleVoicePlay,
    required this.onLongPress,
  });

  final Message message;
  final bool showSenderName;
  final bool isPlayingVoice;
  final double playbackProgress;
  final VoidCallback onToggleVoicePlay;
  final VoidCallback onLongPress;

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final outgoing =
        CupertinoDynamicColor.resolve(AppColors.outgoingBubble, context);
    final incoming =
        CupertinoDynamicColor.resolve(AppColors.incomingBubble, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);

    final isMine = message.isMine;
    final bubbleColor = isMine ? outgoing : incoming;
    final textColor = isMine ? CupertinoColors.white : label;
    final metaColor = isMine
        ? CupertinoColors.white.withValues(alpha: 0.78)
        : secondaryLabel;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: message.isDeletedForEveryone ? null : onLongPress,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 290),
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 3,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(AppSpacing.radiusLg),
              topRight: const Radius.circular(AppSpacing.radiusLg),
              bottomLeft: Radius.circular(isMine ? AppSpacing.radiusLg : 4),
              bottomRight: Radius.circular(isMine ? 4 : AppSpacing.radiusLg),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showSenderName && !isMine && !message.isDeletedForEveryone)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    message.senderName,
                    style: AppTypography.caption.copyWith(
                      color: primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (message.forwardedFromName != null &&
                  !message.isDeletedForEveryone)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${AppStrings.forwardedFrom} ${message.forwardedFromName}',
                    style: AppTypography.caption.copyWith(
                      color: metaColor,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              if (message.replyToPreview != null &&
                  !message.isDeletedForEveryone)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isMine
                        ? CupertinoColors.white.withValues(alpha: 0.16)
                        : secondaryLabel.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: Border(
                      left: BorderSide(
                        color: isMine ? CupertinoColors.white : primary,
                        width: 2.5,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.replyToSenderName != null)
                        Text(
                          message.replyToSenderName!,
                          style: AppTypography.caption.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Text(
                        message.replyToPreview!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(color: metaColor),
                      ),
                    ],
                  ),
                ),
              if (message.isDeletedForEveryone)
                Text(
                  AppStrings.deletedMessageText,
                  style: AppTypography.body.copyWith(
                    color: metaColor,
                    fontStyle: FontStyle.italic,
                  ),
                )
              else if (message.isVoice)
                VoiceMessageBubble(
                  durationSeconds: message.voiceDurationSeconds ?? 1,
                  isMine: isMine,
                  isPlaying: isPlayingVoice,
                  progress: playbackProgress,
                  onTogglePlay: onToggleVoicePlay,
                )
              else
                Text(
                  message.text,
                  style: AppTypography.body.copyWith(color: textColor),
                ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.isPinned && !message.isDeletedForEveryone) ...[
                    Icon(CupertinoIcons.pin_fill, size: 11, color: metaColor),
                    const SizedBox(width: 4),
                  ],
                  if (message.isEdited && !message.isDeletedForEveryone) ...[
                    Text(
                      AppStrings.editedTag,
                      style: AppTypography.caption.copyWith(color: metaColor),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    _formatTime(message.createdAt),
                    style: AppTypography.caption.copyWith(color: metaColor),
                  ),
                  if (isMine && !message.isDeletedForEveryone) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.status == MessageStatus.read
                          ? CupertinoIcons.checkmark_alt_circle_fill
                          : CupertinoIcons.checkmark_alt,
                      size: 13,
                      color: metaColor,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
