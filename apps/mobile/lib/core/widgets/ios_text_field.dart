import 'package:cupertino_ui/cupertino_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// iOS-styled labeled text field with error and disabled states.
class IosTextField extends StatelessWidget {
  const IosTextField({
    super.key,
    required this.controller,
    required this.label,
    this.placeholder,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.errorText,
    this.prefixIcon,
    this.onSubmitted,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? placeholder;
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int maxLines;
  final String? errorText;
  final IconData? prefixIcon;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);
    final labelColor = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final separator = CupertinoDynamicColor.resolve(AppColors.separator, context);
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.xxs,
            bottom: AppSpacing.xxs,
          ),
          child: Text(
            label,
            style: AppTypography.footnote.copyWith(
              color: secondaryLabel,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        CupertinoTextField(
          controller: controller,
          enabled: enabled,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          maxLines: maxLines,
          onSubmitted: onSubmitted,
          onChanged: onChanged,
          placeholder: placeholder,
          placeholderStyle: AppTypography.body.copyWith(
            color: secondaryLabel.withValues(alpha: 0.7),
          ),
          style: AppTypography.body.copyWith(
            color: enabled ? labelColor : secondaryLabel,
          ),
          prefix: prefixIcon != null
              ? Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.sm),
                  child: Icon(prefixIcon, size: 18, color: secondaryLabel),
                )
              : null,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: enabled ? surface : surface.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: errorText != null ? destructive : separator,
              width: errorText != null ? 1.2 : 0.6,
            ),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xxs,
              left: AppSpacing.xxs,
            ),
            child: Text(
              errorText!,
              style: AppTypography.caption.copyWith(color: destructive),
            ),
          ),
      ],
    );
  }
}
