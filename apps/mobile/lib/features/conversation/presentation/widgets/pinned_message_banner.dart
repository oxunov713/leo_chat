import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/message.dart';

/// Top banner showing the currently pinned message in a conversation.
class PinnedMessageBanner extends StatelessWidget {
  const PinnedMessageBanner({
    super.key,
    required this.message,
    required this.onUnpin,
  });

  final Message message;
  final VoidCallback onUnpin;

  @override
  Widget build(BuildContext context) {
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final separator = CupertinoDynamicColor.resolve(AppColors.separator, context);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(bottom: BorderSide(color: separator, width: 0.4)),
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
                  AppStrings.pinnedMessageTitle,
                  style: AppTypography.caption.copyWith(
                    color: primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  message.isVoice
                      ? AppStrings.voiceMessagePreview
                      : message.text,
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
            onPressed: onUnpin,
            child: Icon(
              CupertinoIcons.xmark_circle_fill,
              size: 18,
              color: secondaryLabel,
            ),
          ),
        ],
      ),
    );
  }
}
