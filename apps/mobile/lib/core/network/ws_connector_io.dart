import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

WebSocketChannel? connectAuthorizedWebSocket(Uri uri, String accessToken) {
  return IOWebSocketChannel.connect(
    uri,
    headers: {'Authorization': 'Bearer $accessToken'},
  );
}
