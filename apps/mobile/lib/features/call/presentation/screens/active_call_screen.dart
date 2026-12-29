import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/service_locator.dart';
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

/// Full-screen iOS active/connecting call UI with mute, speaker, camera, and
/// end call controls.
class ActiveCallScreen extends StatelessWidget {
  const ActiveCallScreen({super.key, required this.session});

  final CallSession session;

  String _formatDuration(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  VideoTrack? _remoteVideoTrack(Room? room) {
    if (room == null) return null;
    for (final participant in room.remoteParticipants.values) {
      for (final pub in participant.videoTrackPublications) {
        if (pub.subscribed && pub.track != null && !pub.muted) {
          return pub.track;
        }
      }
    }
    return null;
  }

  VideoTrack? _localVideoTrack(Room? room) {
    if (room == null) return null;
    for (final pub
        in room.localParticipant?.videoTrackPublications ??
            const <LocalTrackPublication<LocalVideoTrack>>[]) {
      if (pub.track != null && !pub.muted) {
        return pub.track;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);
    final statusText = session.status == CallStatus.connecting
        ? AppStrings.connecting
        : _formatDuration(session.elapsedSeconds);

    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF101216),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xl,
          ),
          child: Column(
            children: [
              if (AppConfig.useMockData)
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
              const SizedBox(height: AppSpacing.lg),
              if (session.type == CallType.video)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final engine = ServiceLocator.callRepository.rtcEngine;
                      final room = engine is Room ? engine : null;
                      final remoteTrack = _remoteVideoTrack(room);
                      final localTrack = _localVideoTrack(room);
                      return Container(
                        width: double.infinity,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1D2129),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusLg),
                        ),
                        child: Stack(
                          children: [
                            if (remoteTrack != null)
                              Positioned.fill(
                                child: VideoTrackRenderer(remoteTrack),
                              )
                            else
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IosAvatar(name: session.peerName, size: 88),
                                    const SizedBox(height: AppSpacing.md),
                                    Text(
                                      session.peerName,
                                      style: AppTypography.title2.copyWith(
                                        color: CupertinoColors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      statusText,
                                      style: AppTypography.subheadline.copyWith(
                                        color: CupertinoColors.white
                                            .withValues(alpha: 0.75),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Positioned(
                              right: AppSpacing.md,
                              bottom: AppSpacing.md,
                              child: Container(
                                width: 92,
                                height: 124,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2C313C),
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusMd,
                                  ),
                                  border: Border.all(
                                    color: CupertinoColors.white
                                        .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: localTrack != null && session.isCameraOn
                                    ? VideoTrackRenderer(localTrack)
                                    : Center(
                                        child: Icon(
                                          session.isCameraOn
                                              ? CupertinoIcons.person_fill
                                              : CupertinoIcons
                                                  .video_camera_solid,
                                          color: CupertinoColors.white
                                              .withValues(alpha: 0.75),
                                          size: 32,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                )
              else ...[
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
                  statusText,
                  style: AppTypography.body.copyWith(
                    color: CupertinoColors.white.withValues(alpha: 0.75),
                  ),
                ),
                const Spacer(),
              ],
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  CallControlButton(
                    icon: session.isMuted
                        ? CupertinoIcons.mic_off
                        : CupertinoIcons.mic_fill,
                    label: session.isMuted
                        ? AppStrings.unmute
                        : AppStrings.mute,
                    isActive: session.isMuted,
                    onPressed: () {
                      context.read<CallBloc>().add(const CallMuteToggled());
                    },
                  ),
                  CallControlButton(
                    icon: session.isCameraOn
                        ? CupertinoIcons.videocam_fill
                        : CupertinoIcons.video_camera,
                    label: session.isCameraOn
                        ? AppStrings.camera
                        : AppStrings.cameraOff,
                    isActive: !session.isCameraOn,
                    onPressed: () {
                      context.read<CallBloc>().add(const CallCameraToggled());
                    },
                  ),
                  CallControlButton(
                    icon: CupertinoIcons.speaker_2_fill,
                    label: AppStrings.speaker,
                    isActive: session.isSpeakerOn,
                    onPressed: () {
                      context.read<CallBloc>().add(const CallSpeakerToggled());
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              CallControlButton(
                icon: CupertinoIcons.phone_down_fill,
                label: AppStrings.endCall,
                backgroundColor: destructive,
                foregroundColor: CupertinoColors.white,
                onPressed: () {
                  context.read<CallBloc>().add(const CallDeclinedOrEnded());
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}
