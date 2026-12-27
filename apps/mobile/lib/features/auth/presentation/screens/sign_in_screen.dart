import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ios_button.dart';
import '../../../../core/widgets/ios_text_field.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../widgets/social_auth_buttons.dart';
import 'register_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController(
    text: AppConfig.useMockData ? 'amir@leochat.uz' : '',
  );
  final _passwordController = TextEditingController(
    text: AppConfig.useMockData ? '123456' : '',
  );

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    context.read<AuthBloc>().add(
          AuthSignInSubmitted(
            email: _emailController.text,
            password: _passwordController.text,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final destructive =
        CupertinoDynamicColor.resolve(AppColors.destructive, context);
    final primary = CupertinoDynamicColor.resolve(AppColors.primary, context);

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: const CupertinoNavigationBar(
        middle: Text(AppStrings.signIn),
        previousPageTitle: AppStrings.back,
      ),
      child: SafeArea(
        child: BlocConsumer<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state.status == AuthStatus.authenticated &&
                Navigator.of(context).canPop()) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          },
          builder: (context, state) {
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (state.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: destructive.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: AppTypography.subheadline.copyWith(
                        color: destructive,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                IosTextField(
                  controller: _emailController,
                  label: AppStrings.emailLabel,
                  placeholder: AppStrings.emailPlaceholder,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: CupertinoIcons.mail,
                  enabled: !state.isSubmitting,
                ),
                const SizedBox(height: AppSpacing.md),
                IosTextField(
                  controller: _passwordController,
                  label: AppStrings.passwordLabel,
                  placeholder: AppStrings.passwordPlaceholder,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  prefixIcon: CupertinoIcons.lock,
                  enabled: !state.isSubmitting,
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: AppSpacing.lg),
                IosButton(
                  label: AppStrings.signIn,
                  isLoading: state.isSubmitting,
                  onPressed: state.isSubmitting ? null : _submit,
                ),
                const SizedBox(height: AppSpacing.xl),
                SocialAuthButtons(
                  isDisabled: state.isSubmitting,
                  onProviderTap: (provider) {
                    context
                        .read<AuthBloc>()
                        .add(AuthProviderSignInRequested(provider));
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                CupertinoButton(
                  onPressed: state.isSubmitting
                      ? null
                      : () {
                          context.read<AuthBloc>().add(const AuthErrorCleared());
                          Navigator.of(context).pushReplacement(
                            CupertinoPageRoute<void>(
                              builder: (_) => const RegisterScreen(),
                            ),
                          );
                        },
                  child: Text(
                    AppStrings.noAccountYet,
                    style: AppTypography.subheadline.copyWith(color: primary),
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
