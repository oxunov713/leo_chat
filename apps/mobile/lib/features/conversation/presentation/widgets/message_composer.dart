import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// Bottom message input bar with text field, send button, and voice record trigger.
class MessageComposer extends StatelessWidget {
  const MessageComposer({
    super.key,
    required this.controller,
    required this.hasText,
    required this.isSending,
    required this.onChanged,
    required this.onSendText,
    required this.onStartVoiceRecord,
  });

  final TextEditingController controller;
  final bool hasText;
  final bool isSending;
  final ValueChanged<String> onChanged;
  final VoidCallback onSendText;
  final VoidCallback onStartVoiceRecord;

  @override
  Widget build(BuildContext context) {
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);
    final separator = CupertinoDynamicColor.resolve(AppColors.separator, context);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: separator, width: 0.4)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: CupertinoTextField(
              controller: controller,
              enabled: !isSending,
              onChanged: onChanged,
              minLines: 1,
              maxLines: 4,
              placeholder: AppStrings.messagePlaceholder,
              placeholderStyle: AppTypography.body.copyWith(
                color: secondaryLabel,
              ),
              style: AppTypography.body.copyWith(color: label),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: separator, width: 0.5),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          if (hasText)
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: isSending ? null : onSendText,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: primary,
                  shape: BoxShape.circle,
                ),
                child: isSending
                    ? const CupertinoActivityIndicator(
                        color: CupertinoColors.white,
                      )
                    : const Icon(
                        CupertinoIcons.arrow_up,
                        color: CupertinoColors.white,
                        size: 19,
                      ),
              ),
            )
          else
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: isSending ? null : onStartVoiceRecord,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.mic_fill,
                  color: primary,
                  size: 19,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
