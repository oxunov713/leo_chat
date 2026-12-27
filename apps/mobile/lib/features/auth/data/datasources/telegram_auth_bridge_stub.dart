import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import '../../../../core/error/app_failure.dart';
import 'telegram_auth_credential.dart';

const _redirectUri = 'leochat://telegram-auth';
const _callbackScheme = 'leochat';

/// Starts Telegram OIDC with PKCE. The authorization code is returned to the
/// app; the backend exchanges it with Telegram using its Render-only secret.
Future<TelegramAuthCredential> obtainTelegramCredential({
  required String clientId,
}) async {
  final verifier = _randomUrlSafe(32);
  final nonce = _randomUrlSafe(24);
  final state = _randomUrlSafe(24);
  final challenge = base64UrlEncode(sha256.convert(utf8.encode(verifier)).bytes)
      .replaceAll('=', '');

  final authorizationUri = Uri.https('oauth.telegram.org', '/auth', {
    'client_id': clientId,
    'redirect_uri': _redirectUri,
    'response_type': 'code',
    'scope': 'openid profile',
    'state': state,
    'nonce': nonce,
    'code_challenge': challenge,
    'code_challenge_method': 'S256',
  });

  try {
    final callback = await FlutterWebAuth2.authenticate(
      url: authorizationUri.toString(),
      callbackUrlScheme: _callbackScheme,
    );
    final callbackUri = Uri.parse(callback);
    if (callbackUri.queryParameters['state'] != state) {
      throw const UnauthorizedFailure(
        'Telegram javobini tekshirib bo‘lmadi. Qayta urinib ko‘ring.',
      );
    }
    final error = callbackUri.queryParameters['error'];
    if (error != null && error.isNotEmpty) {
      throw UnauthorizedFailure('Telegram login xatosi: $error');
    }
    final code = callbackUri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw const UnauthorizedFailure(
        'Telegram authorization code qaytarmadi.',
      );
    }
    return TelegramAuthCredential.authorizationCode(
      code: code,
      codeVerifier: verifier,
      redirectUri: _redirectUri,
      nonce: nonce,
    );
  } on AppFailure {
    rethrow;
  } catch (_) {
    throw const UnauthorizedFailure(
      'Telegram orqali kirish yakunlanmadi. Qayta urinib ko‘ring.',
    );
  }
}

String _randomUrlSafe(int byteLength) {
  final random = Random.secure();
  final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}
