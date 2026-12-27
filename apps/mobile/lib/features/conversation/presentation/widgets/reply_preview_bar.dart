import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/message.dart';

/// Preview bar above the composer when replying to or editing a message.
class ReplyPreviewBar extends StatelessWidget {
  const ReplyPreviewBar({
    super.key,
    this.replyTo,
    this.editingMessage,
    required this.onClear,
  });

  final Message? replyTo;
  final Message? editingMessage;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final target = editingMessage ?? replyTo;
    if (target == null) return const SizedBox.shrink();

    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final separator = CupertinoDynamicColor.resolve(AppColors.separator, context);

    final title = editingMessage != null
        ? AppStrings.editingMessage
        : '${AppStrings.replyingTo} ${target.senderName}';

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: separator, width: 0.4)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(width: 2.5, height: 32, color: primary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.caption.copyWith(
                    color: primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  target.isVoice ? AppStrings.voiceMessagePreview : target.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.footnote.copyWith(color: label),
                ),
              ],
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(28, 28),
            onPressed: onClear,
            child: Icon(
              CupertinoIcons.xmark,
              size: 18,
              color: secondaryLabel,
            ),
          ),
        ],
      ),
    );
  }
}
