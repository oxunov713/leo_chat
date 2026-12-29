import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/call_session.dart';
import '../../domain/entities/call_types.dart';
import '../../domain/repositories/call_repository.dart';

/// Real [CallRepository] backed by `/api/v1/calls*` signaling and LiveKit.
class ApiCallRepository implements CallRepository {
  ApiCallRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;
  final _remoteUidController = StreamController<int?>.broadcast();

  Room? _room;
  EventsListener<RoomEvent>? _roomListener;
  String? _activeChannelId;
  CallType _activeType = CallType.audio;
  bool _isIncomingRinging = false;

  @override
  Stream<int?> get remoteUidChanges => _remoteUidController.stream;

  @override
  String? get activeChannelId => _activeChannelId;

  @override
  Object? get rtcEngine => _room;

  @override
  Future<CallSession> startOutgoingCall({
    required String peerName,
    required CallType type,
    String? conversationId,
  }) async {
    if (conversationId == null || conversationId.isEmpty) {
      throw const ValidationFailure('Suhbat ID topilmadi.');
    }
    await _ensurePermissions(type);

    final created = await _api.post(
      '/calls',
      body: {
        'conversation_id': conversationId,
        'media_kind': type == CallType.video ? 'video' : 'audio',
      },
    ) as Map<String, dynamic>;

    final callId = created['id'] as String;
    _activeType = type;
    _isIncomingRinging = false;

    try {
      await _joinRoomForCall(callId: callId, type: type);
    } catch (e) {
      await _api.post('/calls/$callId/end').catchError((_) => null);
      rethrow;
    }

    return CallSession(
      callId: callId,
      peerName: peerName,
      type: type,
      status: CallStatus.connecting,
      isCameraOn: type == CallType.video,
      isSpeakerOn: type == CallType.video,
    );
  }

  @override
  Future<CallSession> receiveIncomingCall({
    required String peerName,
    required CallType type,
    String? callId,
    String? conversationId,
  }) async {
    _activeType = type;
    _isIncomingRinging = true;
    return CallSession(
      callId: callId ?? '',
      peerName: peerName,
      type: type,
      status: CallStatus.incoming,
      isCameraOn: type == CallType.video,
      isSpeakerOn: type == CallType.video,
    );
  }

  @override
  Future<void> acceptCall(String callId) async {
    await _ensurePermissions(_activeType);
    await _api.post('/calls/$callId/accept');
    _isIncomingRinging = false;
    await _joinRoomForCall(callId: callId, type: _activeType);
  }

  @override
  Future<void> endCall(String callId) async {
    final wasIncoming = _isIncomingRinging;
    _isIncomingRinging = false;
    await _disposeRoom();
    if (callId.isEmpty) return;
    try {
      await _api.post(
        wasIncoming ? '/calls/$callId/decline' : '/calls/$callId/end',
      );
    } catch (_) {
      // Ignore if call already ended on server.
    }
  }

  @override
  Future<void> setMuted(bool muted) async {
    await _room?.localParticipant?.setMicrophoneEnabled(!muted);
  }

  @override
  Future<void> setSpeaker(bool enabled) async {
    if (!kIsWeb) {
      await AudioManager.instance.setSpeakerOutputPreferred(enabled);
    }
  }

  @override
  Future<void> setCameraEnabled(bool enabled) async {
    await _room?.localParticipant?.setCameraEnabled(enabled);
  }

  Future<void> _ensurePermissions(CallType type) async {
    if (kIsWeb) return;
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      throw const UnauthorizedFailure('Mikrofon ruxsati berilmadi.');
    }
    if (type == CallType.video) {
      final cam = await Permission.camera.request();
      if (!cam.isGranted) {
        throw const UnauthorizedFailure('Kamera ruxsati berilmadi.');
      }
    }
  }

  Future<void> _joinRoomForCall({
    required String callId,
    required CallType type,
  }) async {
    final tokenData = await _api.post('/calls/$callId/token')
        as Map<String, dynamic>;
    final rawUrl = (tokenData['url'] as String?) ?? AppConfig.livekitUrl;
    final url = rawUrl.trim();
    final roomName = (tokenData['room'] as String?) ?? '';
    final token = tokenData['token'] as String;
    if (url.isEmpty || token.isEmpty) {
      throw const NotConfiguredFailure(
        'Qo‘ng‘iroqlar uchun LiveKit server manzili sozlanmagan.',
      );
    }

    await _disposeRoom();
    final room = Room(
      roomOptions: const RoomOptions(
        adaptiveStream: true,
        dynacast: true,
      ),
    );
    final listener = room.createListener();
    listener
      ..on<ParticipantConnectedEvent>((_) {
        _remoteUidController.add(1);
      })
      ..on<ParticipantDisconnectedEvent>((_) {
        if (room.remoteParticipants.isEmpty) {
          _remoteUidController.add(null);
        }
      })
      ..on<RoomDisconnectedEvent>((_) {
        _remoteUidController.add(null);
      });

    try {
      await room.connect(url, token);
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (type == CallType.video) {
        await room.localParticipant?.setCameraEnabled(true);
        if (!kIsWeb) {
          await AudioManager.instance.setSpeakerOutputPreferred(true);
        }
      } else if (!kIsWeb) {
        await AudioManager.instance.setSpeakerOutputPreferred(false);
      }
    } catch (error) {
      await room.disconnect().catchError((_) => false);
      await listener.dispose().catchError((_) => false);
      await room.dispose().catchError((_) => false);
      final msg = error.toString().toLowerCase();
      if (msg.contains('permission') ||
          msg.contains('notallowed') ||
          msg.contains('denied')) {
        throw const UnauthorizedFailure(
          'Mikrofon yoki kamera ruxsati berilmadi. Brauzer/ilova sozlamalaridan ruxsat bering.',
        );
      }
      throw const NetworkFailure(
        'LiveKit qo‘ng‘iroq xonasiga ulanib bo‘lmadi.',
      );
    }

    _room = room;
    _roomListener = listener;
    _activeChannelId = roomName;
    if (room.remoteParticipants.isNotEmpty) {
      _remoteUidController.add(1);
    }
  }

  Future<void> _disposeRoom() async {
    final listener = _roomListener;
    final room = _room;
    _roomListener = null;
    _room = null;
    _activeChannelId = null;
    try {
      await listener?.dispose();
    } catch (_) {}
    try {
      await room?.disconnect();
    } catch (_) {}
    try {
      await room?.dispose();
    } catch (_) {}
  }
}
