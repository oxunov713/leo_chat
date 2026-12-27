import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_avatar.dart';
import '../../domain/entities/call_session.dart';
import '../../domain/entities/call_types.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';
import '../widgets/call_control_button.dart';

/// Full-screen iOS incoming call UI with Accept & Decline actions.
class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({super.key, required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);
    final success = CupertinoDynamicColor.resolve(AppColors.success, context);

    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF121418),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xl,
          ),
          child: Column(
            children: [
              if (!AppConfig.isAgoraConfigured)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: CupertinoColors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Text(
                    AppStrings.callMockNotice,
                    textAlign: TextAlign.center,
                    style: AppTypography.caption.copyWith(
                      color: CupertinoColors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              const Spacer(),
              IosAvatar(name: session.peerName, size: 108),
              const SizedBox(height: AppSpacing.lg),
              Text(
                session.peerName,
                style: AppTypography.largeTitle.copyWith(
                  color: CupertinoColors.white,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                session.type == CallType.video
                    ? AppStrings.incomingVideoCall
                    : AppStrings.incomingAudioCall,
                style: AppTypography.body.copyWith(
                  color: CupertinoColors.white.withValues(alpha: 0.75),
                ),
              ),
              const Spacer(flex: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  CallControlButton(
                    icon: CupertinoIcons.phone_down_fill,
                    label: AppStrings.decline,
                    backgroundColor: destructive,
                    foregroundColor: CupertinoColors.white,
                    onPressed: () {
                      context
                          .read<CallBloc>()
                          .add(const CallDeclinedOrEnded());
                    },
                  ),
                  CallControlButton(
                    icon: session.type == CallType.video
                        ? CupertinoIcons.videocam_fill
                        : CupertinoIcons.phone_fill,
                    label: AppStrings.accept,
                    backgroundColor: success,
                    foregroundColor: CupertinoColors.white,
                    onPressed: () {
                      context.read<CallBloc>().add(const CallAccepted());
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}
