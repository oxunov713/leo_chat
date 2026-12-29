import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';

import '../../../../core/error/app_failure.dart';
import 'telegram_auth_credential.dart';

@JS('Telegram.Login.auth')
external void _telegramLoginAuth(
  _TelegramAuthOptions options,
  JSFunction callback,
);

@JS()
@anonymous
extension type _TelegramAuthOptions._(JSObject _) implements JSObject {
  external factory _TelegramAuthOptions({
    @JS('client_id') required int clientId,
    JSAny? scope,
    String? nonce,
  });
}

@JS()
@anonymous
extension type _TelegramAuthResult._(JSObject _) implements JSObject {
  @JS('id_token')
  external String? get idToken;
  external String? get error;
}

/// Opens Telegram's OIDC popup via `telegram-login.js` and returns the signed
/// `id_token` JWT for verification at `POST /api/v1/auth/providers/telegram`.
Future<TelegramAuthCredential> obtainTelegramCredential({
  required String clientId,
}) async {
  final numericClientId = int.tryParse(clientId.trim());
  if (numericClientId == null || numericClientId <= 0) {
    throw const NotConfiguredFailure(
      'Telegram client ID raqam bo‘lishi kerak. BotFather sozlamasini tekshiring.',
    );
  }

  final completer = Completer<TelegramAuthCredential>();
  final nonce = _randomUrlSafe(24);

  try {
    final options = _TelegramAuthOptions(
      clientId: numericClientId,
      scope: <JSString>['profile'.toJS].toJS,
      nonce: nonce,
    );

    final callback = ((JSAny? rawResult) {
      if (completer.isCompleted) return;
      try {
        if (rawResult == null) {
          completer.completeError(
            const UnauthorizedFailure('Telegram orqali kirish bekor qilindi.'),
          );
          return;
        }
        final result = rawResult as _TelegramAuthResult;
        final error = result.error;
        if (error != null && error.isNotEmpty) {
          completer.completeError(
            UnauthorizedFailure('Telegram xatosi: $error'),
          );
          return;
        }
        final token = result.idToken;
        if (token == null || token.isEmpty) {
          completer.completeError(
            const UnauthorizedFailure(
              'Telegram ID token olinmadi. BotFather sozlamalarini tekshiring.',
            ),
          );
          return;
        }
        completer.complete(TelegramAuthCredential.idToken(token, nonce: nonce));
      } catch (error) {
        completer.completeError(
          NetworkFailure(
            'Telegram javobini o‘qib bo‘lmadi: ${error.runtimeType}.',
          ),
        );
      }
    }).toJS;

    _telegramLoginAuth(options, callback);
  } catch (_) {
    if (!completer.isCompleted) {
      completer.completeError(
        const NotConfiguredFailure(
          'Telegram Login SDK yuklanmadi. Sahifani yangilab qayta urinib ko‘ring.',
        ),
      );
    }
  }

  return completer.future.timeout(
    const Duration(seconds: 45),
    onTimeout: () =>
        throw const UnauthorizedFailure('Telegram orqali kirish vaqti tugadi.'),
  );
}

String _randomUrlSafe(int byteLength) {
  final random = Random.secure();
  final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}
