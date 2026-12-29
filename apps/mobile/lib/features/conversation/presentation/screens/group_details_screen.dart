import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_avatar.dart';
import '../../domain/entities/group_member.dart';
import 'peer_profile_screen.dart';

/// Displays group metadata and participant list with online & admin badges.
class GroupDetailsScreen extends StatelessWidget {
  const GroupDetailsScreen({
    super.key,
    required this.groupTitle,
    required this.members,
  });

  final String groupTitle;
  final List<GroupMember> members;

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: const CupertinoNavigationBar(
        middle: Text(AppStrings.membersTitle),
        previousPageTitle: AppStrings.back,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          children: [
            Column(
              children: [
                IosAvatar(name: groupTitle, size: 80, isGroup: true),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  groupTitle,
                  style: AppTypography.title2.copyWith(color: label),
                ),
                const SizedBox(height: 2),
                Text(
                  '${members.length} ${AppStrings.memberRole.toLowerCase()}',
                  style: AppTypography.subheadline.copyWith(
                    color: secondaryLabel,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            CupertinoListSection.insetGrouped(
              header: Text(AppStrings.membersTitle.toUpperCase()),
              children: members
                  .map(
                    (member) => CupertinoListTile(
                      leading: IosAvatar(
                        name: member.fullName,
                        size: 38,
                        isOnline: member.isOnline,
                      ),
                      title: Text(member.fullName),
                      subtitle: Text(
                        '@${member.username} • ${member.isOnline ? AppStrings.onlineStatus : AppStrings.offlineStatus}',
                      ),
                      additionalInfo: member.isAdmin
                          ? Text(
                              AppStrings.adminRole,
                              style: AppTypography.caption.copyWith(
                                color: primary,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : null,
                      trailing: member.isCurrentUser
                          ? null
                          : const CupertinoListTileChevron(),
                      onTap: member.isCurrentUser
                          ? null
                          : () {
                              Navigator.of(context).push(
                                CupertinoPageRoute<void>(
                                  builder: (_) => PeerProfileScreen(
                                    displayName: member.fullName,
                                    peer: member,
                                  ),
                                ),
                              );
                            },
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
