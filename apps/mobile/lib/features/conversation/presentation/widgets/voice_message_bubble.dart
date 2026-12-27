import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// Voice message bubble content with play/pause button, progress bar,
/// and duration label.
class VoiceMessageBubble extends StatelessWidget {
  const VoiceMessageBubble({
    super.key,
    required this.durationSeconds,
    required this.isMine,
    required this.isPlaying,
    required this.progress,
    required this.onTogglePlay,
  });

  final int durationSeconds;
  final bool isMine;
  final bool isPlaying;
  final double progress;
  final VoidCallback onTogglePlay;

  String _formatDuration(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);

    final fgColor = isMine ? CupertinoColors.white : label;
    final trackBg = isMine
        ? CupertinoColors.white.withValues(alpha: 0.3)
        : secondaryLabel.withValues(alpha: 0.25);
    final trackFill = isMine ? CupertinoColors.white : primary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(34, 34),
          onPressed: onTogglePlay,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isMine
                  ? CupertinoColors.white.withValues(alpha: 0.22)
                  : primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPlaying
                  ? CupertinoIcons.pause_fill
                  : CupertinoIcons.play_arrow_solid,
              size: 18,
              color: CupertinoColors.white,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        SizedBox(
          width: 140,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    children: [
                      Container(color: trackBg),
                      FractionallySizedBox(
                        widthFactor: (isPlaying ? progress : 0.0).clamp(0.0, 1.0),
                        child: Container(color: trackFill),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formatDuration(durationSeconds),
                style: AppTypography.caption.copyWith(
                  color: isMine
                      ? CupertinoColors.white.withValues(alpha: 0.85)
                      : secondaryLabel,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xxs),
        Icon(
          CupertinoIcons.waveform,
          size: 16,
          color: fgColor.withValues(alpha: 0.8),
        ),
      ],
    );
  }
}
