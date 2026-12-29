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
    conversation/              # Text & recorded voice messages, reply, forward, edit, pin, delete, group members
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

`GOOGLE_CLIENT_ID` must be the public **Web application** OAuth client ID and must also be set as backend `GOOGLE_CLIENT_ID`; Android uses it as `serverClientId`. Separately create an Android OAuth client for package `uz.leochat.leo_chat` and register the SHA-1 of the certificate that signs the installed APK (the current release build uses the local debug signing key). Error 28444 means this Android registration or the web client ID does not match. For iOS, provide `GOOGLE_IOS_CLIENT_ID` and register the iOS URL scheme from that client in `ios/Runner/Info.plist`.

Set backend `TELEGRAM_CLIENT_ID` and `TELEGRAM_CLIENT_SECRET` from Telegram Login in `@BotFather`; Flutter accepts either `TELEGRAM_BOT_ID` or `TELEGRAM_CLIENT_ID` as the public client ID. Register `leochat://telegram-auth` as the native redirect URI. For web login, add the deployed Cloudflare Pages domain as an allowed website origin in BotFather and configure the corresponding web redirect URI there. The web build serves `same-origin-allow-popups` so Telegram can return its popup callback. Add the same deployed web origin to the Google OAuth client's authorized JavaScript origins and backend `CORS_ALLOWED_ORIGINS`; missing backend CORS permission appears as a browser network error after Google account selection. See `backend/DEPLOY.md` for backend deployment setup.

Avatar selection/upload and voice recording/upload/playback use the authenticated API. FCM requires a Firebase project with Android and iOS apps registered. Supply `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID` (plus optional `FIREBASE_STORAGE_BUCKET`) using `--dart-define`; set the backend `FCM_SERVICE_ACCOUNT_FILE` to the private service-account JSON path. Without Firebase project options, push registration remains disabled.

## Cloudflare Pages web deployment

The Flutter web app is a static single-page application. Build it locally from `apps/mobile` with the production API URL and public provider IDs supplied through `--dart-define`, then upload the contents of `build/web` using Cloudflare Pages Direct Upload. For example:

```powershell
flutter build web --release `
  --dart-define=USE_MOCK_DATA=false `
  --dart-define=API_BASE_URL=https://YOUR_API_HOST `
  --dart-define=WS_BASE_URL=wss://YOUR_API_HOST/api/v1/realtime `
  --dart-define=GOOGLE_CLIENT_ID=YOUR_WEB_OAUTH_CLIENT_ID `
  --dart-define=TELEGRAM_BOT_ID=YOUR_TELEGRAM_CLIENT_ID
```

In Cloudflare, create a Pages project with **Direct Upload** and select `apps/mobile/build/web` (the directory containing `index.html`) as the upload. After the first deploy, register the assigned `*.pages.dev` origin in Google OAuth and Telegram BotFather; repeat that for a custom domain if one is added. Workers Builds does not include Flutter in its standard build image, so connecting this repository to Workers Builds with an empty build command will not compile the Flutter app.

For an iOS simulator, use `http://localhost:8080` and `ws://localhost:8080/api/v1/realtime` as the API and WebSocket URLs. A physical phone needs the computer's LAN IP instead of `localhost`.

`USE_MOCK_DATA` defaults to `false`, using the real backend repositories for auth and the app’s other API features. Set it to `true` only for local UI previews and tests; mock mode does not perform social sign-in.
