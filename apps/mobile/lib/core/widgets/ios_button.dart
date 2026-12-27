import 'package:cupertino_ui/cupertino_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum IosButtonVariant { primary, secondary, destructive }

/// Consistent iOS-style button with loading and disabled states.
class IosButton extends StatelessWidget {
  const IosButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = IosButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IosButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null || isLoading;
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);
    final surfaceSecondary =
        CupertinoDynamicColor.resolve(AppColors.surfaceSecondary, context);
    final labelColor = CupertinoDynamicColor.resolve(AppColors.label, context);

    Color backgroundColor;
    Color foregroundColor;

    switch (variant) {
      case IosButtonVariant.primary:
        backgroundColor = primary;
        foregroundColor = CupertinoColors.white;
      case IosButtonVariant.secondary:
        backgroundColor = surfaceSecondary;
        foregroundColor = labelColor;
      case IosButtonVariant.destructive:
        backgroundColor = destructive;
        foregroundColor = CupertinoColors.white;
    }

    if (isDisabled) {
      backgroundColor = backgroundColor.withValues(alpha: 0.45);
      foregroundColor = foregroundColor.withValues(alpha: 0.7);
    }

    final child = isLoading
        ? CupertinoActivityIndicator(color: foregroundColor)
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: foregroundColor),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headline.copyWith(color: foregroundColor),
                ),
              ),
            ],
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: 50,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        color: backgroundColor,
        disabledColor: backgroundColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onPressed: isDisabled ? null : onPressed,
        child: child,
      ),
    );
  }
}
