import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/ios_empty_state.dart';
import '../../domain/entities/call_types.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';

/// Calls tab. Shows an accurate status when Agora RTC is not configured.
class CallsTabScreen extends StatelessWidget {
  const CallsTabScreen({super.key});

  void _showNotConfiguredDialog(BuildContext context) {
    showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text(AppStrings.callsTitle),
        content: const Text(
          'Audio va video qo‘ng‘iroqlar uchun Agora RTC SDK va server kalitlari hali sozlanmagan.',
        ),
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

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        middle: const Text(AppStrings.callsTitle),
        trailing: AppConfig.useMockData
            ? CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () {
                  context.read<CallBloc>().add(
                        const OutgoingCallStarted(
                          peerName: 'Madina Alimova',
                          type: CallType.video,
                        ),
                      );
                },
                child: const Icon(CupertinoIcons.videocam),
              )
            : null,
      ),
      child: SafeArea(
        child: AppConfig.useMockData
            ? IosEmptyState(
                icon: CupertinoIcons.phone,
                title: AppStrings.callsEmptyTitle,
                subtitle: AppStrings.callsEmptySubtitle,
                actionLabel: AppStrings.simulateIncomingCall,
                onAction: () {
                  context.read<CallBloc>().add(
                        const IncomingCallReceived(
                          peerName: 'Madina Alimova',
                          type: CallType.audio,
                        ),
                      );
                },
              )
            : IosEmptyState(
                icon: CupertinoIcons.phone_badge_plus,
                title: AppStrings.callsTitle,
                subtitle:
                    'Audio va video qo‘ng‘iroqlar uchun Agora RTC SDK va server kalitlari hali sozlanmagan.',
                actionLabel: AppStrings.ok,
                onAction: () => _showNotConfiguredDialog(context),
              ),
      ),
    );
  }
}
