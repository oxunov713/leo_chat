import 'package:cupertino_ui/cupertino_ui.dart';

import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'ios_button.dart';

/// Polished iOS error state view with optional retry action.
class IosErrorState extends StatelessWidget {
  const IosErrorState({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.exclamationmark_circle,
              size: 48,
              color: destructive,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              AppStrings.errorTitle,
              textAlign: TextAlign.center,
              style: AppTypography.title2.copyWith(color: label),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.subheadline.copyWith(color: secondaryLabel),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              IosButton(
                label: AppStrings.retry,
                onPressed: onRetry,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
