/// Result of the platform-specific Telegram OpenID Connect flow.
class TelegramAuthCredential {
  const TelegramAuthCredential.idToken(this.idToken, {this.nonce})
      : code = null,
        codeVerifier = null,
        redirectUri = null;

  const TelegramAuthCredential.authorizationCode({
    required this.code,
    required this.codeVerifier,
    required this.redirectUri,
    required this.nonce,
  }) : idToken = null;

  final String? idToken;
  final String? code;
  final String? codeVerifier;
  final String? redirectUri;
  final String? nonce;
}
