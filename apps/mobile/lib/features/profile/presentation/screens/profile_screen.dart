import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_avatar.dart';
import '../../../../core/widgets/ios_button.dart';
import '../../../../core/widgets/ios_error_state.dart';
import '../../../../core/widgets/ios_loading_state.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_event.dart';
import '../bloc/profile_state.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    final bloc = context.read<ProfileBloc>();
    if (bloc.state.status == ProfileStatus.initial) {
      bloc.add(const ProfileLoadRequested());
    }
  }

  void _confirmSignOut() {
    showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text(AppStrings.signOutConfirmTitle),
        content: const Text(AppStrings.signOutConfirmMessage),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.cancel),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(dialogContext).pop();
              context.read<AuthBloc>().add(const AuthSignOutRequested());
            },
            child: const Text(AppStrings.signOut),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        middle: const Text(AppStrings.profileTitle),
        trailing: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) {
            final profile = state.profile;
            return CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: profile == null
                  ? null
                  : () {
                      Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => EditProfileScreen(profile: profile),
                        ),
                      );
                    },
              child: const Text(AppStrings.edit),
            );
          },
        ),
      ),
      child: SafeArea(
        child: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) {
            if (state.status == ProfileStatus.loading &&
                state.profile == null) {
              return const IosLoadingState();
            }
            if (state.status == ProfileStatus.failure &&
                state.profile == null) {
              return IosErrorState(
                message: state.errorMessage ?? AppStrings.unknownError,
                onRetry: () => context
                    .read<ProfileBloc>()
                    .add(const ProfileLoadRequested()),
              );
            }

            final profile = state.profile;
            if (profile == null) {
              return const IosLoadingState();
            }

            return ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              children: [
                Column(
                  children: [
                    IosAvatar(
                      name: profile.fullName,
                      imageUrl: profile.avatarUrl,
                      size: 88,
                      isOnline: true,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      profile.fullName,
                      style: AppTypography.title2.copyWith(color: label),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${profile.username}',
                      style: AppTypography.subheadline.copyWith(
                        color: secondaryLabel,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                CupertinoListSection.insetGrouped(
                  children: [
                    CupertinoListTile(
                      title: const Text(AppStrings.firstNameLabel),
                      additionalInfo: Text(profile.firstName),
                    ),
                    CupertinoListTile(
                      title: const Text(AppStrings.lastNameLabel),
                      additionalInfo: Text(profile.lastName),
                    ),
                    CupertinoListTile(
                      title: const Text(AppStrings.usernameLabel),
                      additionalInfo: Text('@${profile.username}'),
                    ),
                    CupertinoListTile(
                      title: const Text(AppStrings.bioLabel),
                      subtitle: Text(
                        profile.bio.isEmpty
                            ? AppStrings.profileEmptyBio
                            : profile.bio,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md,
                  ),
                  child: IosButton(
                    label: AppStrings.signOut,
                    variant: IosButtonVariant.destructive,
                    icon: CupertinoIcons.square_arrow_right,
                    onPressed: _confirmSignOut,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
