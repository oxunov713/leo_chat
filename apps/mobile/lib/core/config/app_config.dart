/// Build-time application configuration read via `--dart-define`.
///
/// No secrets, OAuth client secrets, or Agora tokens are committed here.
/// Until `docs/openapi.yaml` and backend endpoints are available, the app
/// runs against local mock repositories when [useMockData] is true.
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const String wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: '',
  );

  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '',
  );

  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue: '',
  );

  static const String appleServiceId = String.fromEnvironment(
    'APPLE_SERVICE_ID',
    defaultValue: '',
  );

  static const String facebookAppId = String.fromEnvironment(
    'FACEBOOK_APP_ID',
    defaultValue: '',
  );

  static const String telegramBotId = String.fromEnvironment(
    'TELEGRAM_BOT_ID',
    defaultValue: '',
  );

  static const String agoraAppId = String.fromEnvironment(
    'AGORA_APP_ID',
    defaultValue: '',
  );

  static const bool useMockData = bool.fromEnvironment(
    'USE_MOCK_DATA',
    defaultValue: true,
  );

  static bool get isBackendConfigured =>
      apiBaseUrl.isNotEmpty && wsBaseUrl.isNotEmpty;

  static bool get isAgoraConfigured => agoraAppId.isNotEmpty;

  static bool isSocialProviderConfigured(String providerKey) {
    return switch (providerKey) {
      'google' => googleClientId.isNotEmpty,
      'apple' => appleServiceId.isNotEmpty,
      'facebook' => facebookAppId.isNotEmpty,
      'telegram' => telegramBotId.isNotEmpty,
      _ => false,
    };
  }
}
