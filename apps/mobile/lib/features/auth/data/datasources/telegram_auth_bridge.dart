import 'telegram_auth_bridge_stub.dart'
    if (dart.library.js_interop) 'telegram_auth_bridge_web.dart' as impl;
import 'telegram_auth_credential.dart';

Future<TelegramAuthCredential> obtainTelegramCredential({
  required String clientId,
}) =>
    impl.obtainTelegramCredential(clientId: clientId);
