import 'package:web_socket_channel/web_socket_channel.dart';

import 'ws_connector_stub.dart'
    if (dart.library.io) 'ws_connector_io.dart'
    if (dart.library.js_interop) 'ws_connector_web.dart' as impl;

/// Connects to the backend WebSocket with `Authorization: Bearer <token>` on
/// native platforms. Returns `null` on Web where browser WebSocket APIs do
/// not allow custom HTTP headers.
WebSocketChannel? connectAuthorizedWebSocket(Uri uri, String accessToken) =>
    impl.connectAuthorizedWebSocket(uri, accessToken);
