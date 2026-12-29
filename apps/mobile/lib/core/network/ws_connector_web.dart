import 'package:web_socket_channel/web_socket_channel.dart';

/// Browser WebSocket API connects using a short-lived ticket query parameter
/// issued by `POST /api/v1/realtime/ticket`.
WebSocketChannel? connectAuthorizedWebSocket(Uri uri, String accessToken) =>
    WebSocketChannel.connect(uri);
