import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// Bottom bar shown while recording a voice message.
class VoiceRecorderBar extends StatelessWidget {
  const VoiceRecorderBar({
    super.key,
    required this.seconds,
    required this.onCancel,
    required this.onSend,
  });

  final int seconds;
  final VoidCallback onCancel;
  final VoidCallback onSend;

  String get _formattedTime {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);

    return Container(
      color: surface,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            onPressed: onCancel,
            child: Text(
              AppStrings.voiceCancel,
              style: AppTypography.subheadline.copyWith(color: destructive),
            ),
          ),
          const Spacer(),
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: destructive,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '${AppStrings.recordingVoice} $_formattedTime',
            style: AppTypography.callout.copyWith(
              color: label,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: onSend,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.arrow_up,
                color: CupertinoColors.white,
                size: 19,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
