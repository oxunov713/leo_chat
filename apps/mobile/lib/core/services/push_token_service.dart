import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../network/api_client.dart';

class PushTokenService {
  PushTokenService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;
  StreamSubscription<String>? _refreshSubscription;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  final _notifications = FlutterLocalNotificationsPlugin();
  bool _notificationsReady = false;
  String? _registeredToken;

  Future<void> registerCurrentDevice() async {
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return;
    }
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      await _initializeForegroundNotifications();
      _messageSubscription ??= FirebaseMessaging.onMessage.listen(
        _showForegroundMessage,
      );
      _refreshSubscription ??= messaging.onRegistered.listen((nextToken) {
        unawaited(_register(nextToken));
      });
      await messaging.register();
    } catch (error) {
      debugPrint('[PushTokenService] FCM token registration skipped: $error');
    }
  }

  Future<void> _initializeForegroundNotifications() async {
    if (_notificationsReady) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _notifications.initialize(settings);
    _notificationsReady = true;
  }

  Future<void> _showForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'leo_chat_messages',
        'Xabarlar',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    await _notifications.show(
      message.messageId.hashCode,
      notification.title ?? 'Leo Chat',
      notification.body ?? '',
      details,
      payload: message.data['conversation_id'],
    );
  }

  Future<void> _register(String token) async {
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    await _api.post(
      '/push-tokens',
      body: {'token': token, 'platform': platform},
    );
    _registeredToken = token;
  }

  Future<void> unregisterCurrentDevice() async {
    final token = _registeredToken;
    await _refreshSubscription?.cancel();
    _refreshSubscription = null;
    if (token != null) {
      try {
        await _api.delete('/push-tokens', body: {'token': token});
      } catch (error) {
        debugPrint('[PushTokenService] token removal failed: $error');
      }
    }
    _registeredToken = null;
    try {
      await FirebaseMessaging.instance.unregister();
    } catch (_) {
      // Firebase may not be initialized in builds without project options.
    }
  }

  Future<void> dispose() async {
    await _refreshSubscription?.cancel();
    await _messageSubscription?.cancel();
  }
}
