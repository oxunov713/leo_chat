import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
import 'sign_in_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    context.read<AuthBloc>().add(
          AuthRegisterSubmitted(
            email: _emailController.text,
            password: _passwordController.text,
            firstName: _firstNameController.text,
            lastName: _lastNameController.text,
            username: _usernameController.text,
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
        middle: Text(AppStrings.register),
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
                Row(
                  children: [
                    Expanded(
                      child: IosTextField(
                        controller: _firstNameController,
                        label: AppStrings.firstNameLabel,
                        placeholder: AppStrings.firstNamePlaceholder,
                        textInputAction: TextInputAction.next,
                        enabled: !state.isSubmitting,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: IosTextField(
                        controller: _lastNameController,
                        label: AppStrings.lastNameLabel,
                        placeholder: AppStrings.lastNamePlaceholder,
                        textInputAction: TextInputAction.next,
                        enabled: !state.isSubmitting,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                IosTextField(
                  controller: _usernameController,
                  label: AppStrings.usernameLabel,
                  placeholder: AppStrings.usernamePlaceholder,
                  prefixIcon: CupertinoIcons.at,
                  textInputAction: TextInputAction.next,
                  enabled: !state.isSubmitting,
                ),
                const SizedBox(height: AppSpacing.md),
                IosTextField(
                  controller: _emailController,
                  label: AppStrings.emailLabel,
                  placeholder: AppStrings.emailPlaceholder,
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: CupertinoIcons.mail,
                  textInputAction: TextInputAction.next,
                  enabled: !state.isSubmitting,
                ),
                const SizedBox(height: AppSpacing.md),
                IosTextField(
                  controller: _passwordController,
                  label: AppStrings.passwordLabel,
                  placeholder: AppStrings.passwordPlaceholder,
                  obscureText: true,
                  prefixIcon: CupertinoIcons.lock,
                  textInputAction: TextInputAction.done,
                  enabled: !state.isSubmitting,
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: AppSpacing.lg),
                IosButton(
                  label: AppStrings.createAccount,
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
                              builder: (_) => const SignInScreen(),
                            ),
                          );
                        },
                  child: Text(
                    AppStrings.alreadyHaveAccount,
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
