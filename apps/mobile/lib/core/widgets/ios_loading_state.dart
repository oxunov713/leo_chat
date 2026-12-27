import 'package:cupertino_ui/cupertino_ui.dart';

import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Centered Cupertino loading indicator with optional message.
class IosLoadingState extends StatelessWidget {
  const IosLoadingState({
    super.key,
    this.message = AppStrings.loading,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CupertinoActivityIndicator(radius: 14),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            style: AppTypography.subheadline.copyWith(color: secondaryLabel),
          ),
        ],
      ),
    );
  }
}
