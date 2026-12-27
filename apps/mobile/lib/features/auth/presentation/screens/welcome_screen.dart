import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_button.dart';
import 'register_screen.dart';
import 'sign_in_screen.dart';

/// Initial iOS welcome screen with Sign In & Register entry points.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final label = CupertinoDynamicColor.resolve(AppColors.label, context);
    final secondaryLabel =
        CupertinoDynamicColor.resolve(AppColors.secondaryLabel, context);
    final surface = CupertinoDynamicColor.resolve(AppColors.surface, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              if (AppConfig.useMockData)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Text(
                    AppStrings.mockModeBanner,
                    textAlign: TextAlign.center,
                    style: AppTypography.caption.copyWith(color: secondaryLabel),
                  ),
                ),
              const Spacer(),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                AppStrings.welcomeTitle,
                textAlign: TextAlign.center,
                style: AppTypography.largeTitle.copyWith(color: label),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                AppStrings.welcomeSubtitle,
                textAlign: TextAlign.center,
                style: AppTypography.body.copyWith(color: secondaryLabel),
              ),
              const Spacer(),
              IosButton(
                label: AppStrings.signIn,
                onPressed: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => const SignInScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              IosButton(
                label: AppStrings.register,
                variant: IosButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => const RegisterScreen(),
                    ),
                  );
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
