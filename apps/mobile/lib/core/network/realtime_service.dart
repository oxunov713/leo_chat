import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'api_client.dart';
import 'ws_connector.dart';

/// Manages the `/api/v1/realtime` WebSocket connection and broadcasts decoded
/// JSON event maps to feature BLoCs.
class RealtimeService {
  RealtimeService({required this._tokenStorage, ApiClient? apiClient})
    : _apiClient = apiClient;

  final TokenStorage _tokenStorage;
  final ApiClient? _apiClient;
  final _eventsController = StreamController<Map<String, dynamic>>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  final Set<String> _subscribedConversations = {};
  final Map<String, Set<Object>> _subscriptionOwners = {};
  static const Object _defaultOwner = 'realtime-service-default';
  bool _shouldStayConnected = false;
  bool _hasConnected = false;

  Stream<Map<String, dynamic>> get events => _eventsController.stream;

  bool get isConnected => _channel != null;

  bool get isWebSocketUnsupportedOnWeb => false;

  Future<void> connect() async {
    if (AppConfig.useMockData || !AppConfig.isBackendConfigured) return;
    _shouldStayConnected = true;

    if (_channel != null) return;
    final token = await _tokenStorage.getAccessToken();
    if (token == null || token.isEmpty) return;

    var uri = Uri.parse('${AppConfig.normalizedWsBaseUrl}/api/v1/realtime');
    try {
      if (kIsWeb) {
        final apiClient = _apiClient;
        if (apiClient == null) return;
        final ticketResponse =
            await apiClient.post('/realtime/ticket') as Map<String, dynamic>;
        final ticket = ticketResponse['ticket'] as String?;
        if (ticket == null || ticket.isEmpty) return;
        uri = uri.replace(queryParameters: {'ticket': ticket});
      }
      final channel = connectAuthorizedWebSocket(uri, token);
      if (channel == null) return;
      _channel = channel;
      if (_hasConnected) {
        _eventsController.add({'type': 'connection.restored'});
      }
      _hasConnected = true;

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

  void subscribeConversation(String conversationId, {Object? owner}) {
    final owners = _subscriptionOwners.putIfAbsent(conversationId, () => {});
    if (!owners.add(owner ?? _defaultOwner) || owners.length > 1) return;
    _subscribedConversations.add(conversationId);
    unawaited(connect());
    _send({
      'type': 'conversation.subscribe',
      'conversation_id': conversationId,
    });
  }

  void unsubscribeConversation(String conversationId, {Object? owner}) {
    final owners = _subscriptionOwners[conversationId];
    if (owners == null || !owners.remove(owner ?? _defaultOwner)) return;
    if (owners.isNotEmpty) return;
    _subscriptionOwners.remove(conversationId);
    _subscribedConversations.remove(conversationId);
    _send({
      'type': 'conversation.unsubscribe',
      'conversation_id': conversationId,
    });
  }

  void unsubscribeOwner(Object owner) {
    for (final conversationId in _subscriptionOwners.keys.toList()) {
      unsubscribeConversation(conversationId, owner: owner);
    }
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
    _subscriptionOwners.clear();
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }
}
