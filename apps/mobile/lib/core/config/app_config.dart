/// Build-time application configuration read via `--dart-define`.
///
/// No secrets, OAuth client secrets, or Agora tokens are committed here.
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://leo-chat-jbr5.onrender.com',
  );

  static const String wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'wss://leo-chat-jbr5.onrender.com',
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
    defaultValue: String.fromEnvironment('TELEGRAM_CLIENT_ID'),
  );

  static const String firebaseApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
  );
  static const String firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const String firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const String firebaseIosBundleId = String.fromEnvironment(
    'FIREBASE_IOS_BUNDLE_ID',
    defaultValue: 'uz.leochat.leo_chat',
  );

  static const String livekitUrl = String.fromEnvironment(
    'LIVEKIT_URL',
    defaultValue: '',
  );

  static const bool useMockData = bool.fromEnvironment(
    'USE_MOCK_DATA',
    defaultValue: false,
  );

  static String get normalizedApiBaseUrl {
    final trimmed = apiBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static String get normalizedWsBaseUrl {
    final trimmed = wsBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static bool get isBackendConfigured =>
      normalizedApiBaseUrl.isNotEmpty && normalizedWsBaseUrl.isNotEmpty;

  static bool get isLiveKitConfigured => livekitUrl.trim().isNotEmpty;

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
