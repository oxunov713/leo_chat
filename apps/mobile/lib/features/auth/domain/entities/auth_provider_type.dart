import 'package:leo_chat/core/l10n/app_strings.dart';

/// Supported authentication providers.
enum AuthProviderType {
  email('email'),
  google('google'),
  apple('apple'),
  facebook('facebook'),
  telegram('telegram');

  const AuthProviderType(this.configKey);

  final String configKey;

  String get buttonLabel => switch (this) {
        AuthProviderType.email => AppStrings.signIn,
        AuthProviderType.google => AppStrings.continueWithGoogle,
        AuthProviderType.apple => AppStrings.continueWithApple,
        AuthProviderType.facebook => AppStrings.continueWithFacebook,
        AuthProviderType.telegram => AppStrings.continueWithTelegram,
      };
}
