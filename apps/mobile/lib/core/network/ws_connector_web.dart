import 'package:web_socket_channel/web_socket_channel.dart';

/// Browser WebSocket API cannot attach custom `Authorization` headers.
/// Returns `null` so the app degrades gracefully to REST refresh on Web.
WebSocketChannel? connectAuthorizedWebSocket(Uri uri, String accessToken) =>
    null;
