# Leo Chat — Flutter Mobile App

iPhone-first, iOS-style (Cupertino) Flutter chat application built with Clean Architecture and `flutter_bloc`.

## Structure

```text
lib/
  app.dart                     # Root CupertinoApp, BLoC providers, auth & call gate
  main.dart                    # Application entry point
  core/
    config/app_config.dart     # Build-time --dart-define configuration
    di/service_locator.dart    # Repository wiring (mock -> real adapters)
    error/app_failure.dart     # Typed failure hierarchy
    l10n/app_strings.dart      # Centralized Uzbek UI strings (ready for l10n)
    navigation/                # CupertinoTabScaffold shell
    theme/                     # iOS colors, typography, spacing, CupertinoThemeData
    widgets/                   # Reusable iOS avatars, buttons, fields, loading/empty/error states
  features/
    auth/                      # Welcome, Sign In, Register, social provider buttons
    profile/                   # Profile view & edit (avatar, first/last name, username, bio)
    chat_list/                 # Direct & group chats, unread badges, search
    conversation/              # Text & voice messages, reply, forward, edit, pin, delete, group members
    call/                      # Incoming & active audio/video call screens and controls
```

Each feature is organized into `domain/` (entities & repository interfaces), `data/` (mock repositories behind interfaces), and `presentation/` (BLoCs, screens, widgets).

## How to Run

From `apps/mobile`:

```bash
flutter pub get
flutter run
```

To run static analysis and tests:

```bash
flutter analyze
flutter test
```

## Build-Time Configuration

Google and Telegram sign-in/register use the Go backend when `USE_MOCK_DATA=false`. Google ID tokens and Telegram OIDC credentials are verified by the backend; native Telegram uses PKCE and the backend exchanges the authorization code with Telegram. Never put provider client secrets in Flutter or pass them as dart defines.

For an Android emulator, run from this directory:

```powershell
flutter run --dart-define=USE_MOCK_DATA=false --dart-define=API_BASE_URL=http://10.0.2.2:8080 --dart-define=WS_BASE_URL=ws://10.0.2.2:8080/api/v1/realtime --dart-define=GOOGLE_CLIENT_ID=YOUR_WEB_OAUTH_CLIENT_ID --dart-define=TELEGRAM_BOT_ID=YOUR_TELEGRAM_CLIENT_ID
```

`GOOGLE_CLIENT_ID` is the public Web OAuth client ID and must also be set as backend `GOOGLE_CLIENT_ID`. Android OAuth credentials must register package `uz.leochat.leo_chat` with the local debug SHA-1. For iOS, provide `GOOGLE_IOS_CLIENT_ID` and register the iOS URL scheme from that client in `ios/Runner/Info.plist`.

Set backend `TELEGRAM_CLIENT_ID` and `TELEGRAM_CLIENT_SECRET` from Telegram Login in `@BotFather`; `TELEGRAM_BOT_ID` is the public client ID used by Flutter and must match. Register `leochat://telegram-auth` as the native redirect URI. In BotFather, add `https://leochatt.netlify.app` as an allowed website origin and `https://leochatt.netlify.app/` as the web redirect URI. See `backend/DEPLOY.md` for deployment setup.

For an iOS simulator, use `http://localhost:8080` and `ws://localhost:8080/api/v1/realtime` as the API and WebSocket URLs. A physical phone needs the computer's LAN IP instead of `localhost`.

`USE_MOCK_DATA` defaults to `false`, using the real backend repositories for auth and the app’s other API features. Set it to `true` only for local UI previews and tests; mock mode does not perform social sign-in.