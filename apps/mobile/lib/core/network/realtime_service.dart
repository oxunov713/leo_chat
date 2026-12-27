import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'ws_connector.dart';

/// Manages the `/api/v1/realtime` WebSocket connection and broadcasts decoded
/// JSON event maps to feature BLoCs.
class RealtimeService {
  RealtimeService({required this._tokenStorage});

  final TokenStorage _tokenStorage;
  final _eventsController = StreamController<Map<String, dynamic>>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  final Set<String> _subscribedConversations = {};
  bool _shouldStayConnected = false;

  Stream<Map<String, dynamic>> get events => _eventsController.stream;

  bool get isConnected => _channel != null;

  bool get isWebSocketUnsupportedOnWeb => kIsWeb;

  Future<void> connect() async {
    if (AppConfig.useMockData || !AppConfig.isBackendConfigured) return;
    if (kIsWeb) return; // Browser WebSocket cannot send Bearer header.
    _shouldStayConnected = true;

    if (_channel != null) return;
    final token = await _tokenStorage.getAccessToken();
    if (token == null || token.isEmpty) return;

    final uri = Uri.parse('${AppConfig.normalizedWsBaseUrl}/api/v1/realtime');
    try {
      final channel = connectAuthorizedWebSocket(uri, token);
      if (channel == null) return;
      _channel = channel;

      _subscription = channel.stream.listen(
        (raw) {
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map<String, dynamic>) {
                _eventsController.add(decoded);
              }
            } catch (_) {
              // Ignore malformed frames
            }
          }
        },
        onError: (_) => _handleDisconnect(),
        onDone: _handleDisconnect,
      );

      for (final cid in _subscribedConversations) {
        _send({'type': 'conversation.subscribe', 'conversation_id': cid});
      }

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        _send({'type': 'ping', 'nonce': '${DateTime.now().millisecondsSinceEpoch}'});
      });
    } catch (_) {
      _handleDisconnect();
    }
  }

  void subscribeConversation(String conversationId) {
    _subscribedConversations.add(conversationId);
    _send({
      'type': 'conversation.subscribe',
      'conversation_id': conversationId,
    });
  }

  void unsubscribeConversation(String conversationId) {
    _subscribedConversations.remove(conversationId);
    _send({
      'type': 'conversation.unsubscribe',
      'conversation_id': conversationId,
    });
  }

  void sendTyping(String conversationId, bool isTyping) {
    _send({
      'type': 'typing.set',
      'conversation_id': conversationId,
      'is_typing': isTyping,
    });
  }

  void _send(Map<String, dynamic> payload) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(jsonEncode(payload));
    } catch (_) {
      // Ignore send errors; disconnect handler will reconnect
    }
  }

  void _handleDisconnect() {
    _pingTimer?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _channel = null;

    if (_shouldStayConnected) {
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(seconds: 4), connect);
    }
  }

  Future<void> disconnect() async {
    _shouldStayConnected = false;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _subscribedConversations.clear();
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }
}
