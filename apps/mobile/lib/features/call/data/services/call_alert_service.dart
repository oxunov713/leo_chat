import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../domain/entities/call_types.dart';
import 'web_notification_bridge.dart';

/// Plays call ringtone / ringback audio and shows incoming call notifications
/// across Web, Android, and iOS.
class CallAlertService {
  CallAlertService();

  static const int _incomingCallNotificationId = 4101;
  static const String _callChannelId = 'leo_chat_calls';
  static const String _callChannelName = 'Qo‘ng‘iroqlar';

  final AudioPlayer _player = AudioPlayer();
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _notificationsInitialized = false;

  Future<void> _ensureInitialized() async {
    if (kIsWeb || _notificationsInitialized) return;
    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _localNotifications.initialize(initSettings);
      _notificationsInitialized = true;
    } catch (_) {
      // Ignore initialization errors in unsupported/test environments.
    }
  }

  Future<void> requestNotificationPermission() async {
    if (kIsWeb) {
      await requestWebNotificationPermission();
      return;
    }
    await _ensureInitialized();
    try {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {
      // Non-fatal if platform permission prompt cannot be shown.
    }
  }

  Future<void> startOutgoingRingback() async {
    await _playLoop('audio/ringback.wav');
  }

  Future<void> startIncomingAlert({
    required String peerName,
    required CallType type,
  }) async {
    await _playLoop('audio/ringtone.wav');
    await _showIncomingNotification(peerName: peerName, type: type);
  }

  Future<void> stopAll() async {
    try {
      await _player.stop();
    } catch (_) {}
    if (kIsWeb) {
      closeWebCallNotification();
      return;
    }
    try {
      await _localNotifications.cancel(_incomingCallNotificationId);
    } catch (_) {}
  }

  Future<void> _playLoop(String assetPath) async {
    try {
      await _player.stop();
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(AssetSource(assetPath));
    } catch (_) {
      // Browser autoplay policy or test environment may block audio.
    }
  }

  Future<void> _showIncomingNotification({
    required String peerName,
    required CallType type,
  }) async {
    final body = type == CallType.video
        ? AppStrings.incomingVideoCall
        : AppStrings.incomingAudioCall;
    if (kIsWeb) {
      await requestWebNotificationPermission();
      showWebCallNotification(title: peerName, body: body);
      return;
    }
    await _ensureInitialized();
    try {
      const androidDetails = AndroidNotificationDetails(
        _callChannelId,
        _callChannelName,
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.call,
        fullScreenIntent: true,
        ongoing: true,
        autoCancel: false,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      );
      await _localNotifications.show(
        _incomingCallNotificationId,
        peerName,
        body,
        const NotificationDetails(
          android: androidDetails,
          iOS: darwinDetails,
          macOS: darwinDetails,
        ),
      );
    } catch (_) {
      // Ignore notification display failures.
    }
  }
}
