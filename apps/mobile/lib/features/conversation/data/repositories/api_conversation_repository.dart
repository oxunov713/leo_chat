import 'dart:typed_data';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/message.dart';
import '../../domain/entities/message_page.dart';
import '../../domain/entities/message_status.dart';
import '../../domain/repositories/conversation_repository.dart';

/// Real HTTP implementation of [ConversationRepository] backed by
/// `/api/v1/conversations/{id}/messages`, `/members`, `/read`, and `/messages/*`.
class ApiConversationRepository implements ConversationRepository {
  ApiConversationRepository({
    required ApiClient apiClient,
    required this._tokenStorage,
  }) : _api = apiClient;

  final ApiClient _api;
  final TokenStorage _tokenStorage;

  @override
  Future<MessagePage> getMessages(String chatId, {String? before}) async {
    final myUserId = await _tokenStorage.getUserId();
    final members = await getGroupMembers(chatId);
    final memberNames = {for (final m in members) m.id: m.fullName};

    final data = await _api.get(
      '/conversations/$chatId/messages',
      queryParameters: {'limit': '50', if (before != null) 'before': before},
    ) as Map<String, dynamic>;

    final rawItems = (data['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();

    // Backend returns newest first (ORDER BY created_at DESC); reverse for chat view.
    final chronological = rawItems.reversed.toList();
    final byId = {for (final item in chronological) item['id'] as String: item};

    final messages = chronological.map((raw) {
      final replyId = raw['reply_to_message_id'] as String?;
      final replyTarget = replyId != null ? byId[replyId] : null;
      return _mapMessage(
        raw,
        myUserId: myUserId,
        memberNames: memberNames,
        replyTarget: replyTarget,
      );
    }).toList();

    // Advance read cursor to the newest message if any.
    if (before == null && messages.isNotEmpty) {
      try {
        await markAsRead(chatId: chatId, messageId: messages.last.id);
      } catch (_) {
        // Non-fatal if read cursor update fails.
      }
    }

    return MessagePage(
      items: messages,
      nextCursor: data['next_cursor'] as String?,
    );
  }

  @override
  Future<void> markAsRead({
    required String chatId,
    required String messageId,
  }) async {
    await _api.post(
      '/conversations/$chatId/read',
      body: {'message_id': messageId},
    );
  }

  @override
  Future<Message> sendTextMessage({
    required String chatId,
    required String text,
    Message? replyTo,
  }) async {
    final myUserId = await _tokenStorage.getUserId();
    final raw = await _api.post(
      '/conversations/$chatId/messages',
      body: {
        'kind': 'text',
        'body': text.trim(),
        if (replyTo != null) 'reply_to_message_id': replyTo.id,
      },
    ) as Map<String, dynamic>;

    return _mapMessage(
      raw,
      myUserId: myUserId,
      memberNames: const {},
      explicitReply: replyTo,
    );
  }

  @override
  Future<Message> sendVoiceMessage({
    required String chatId,
    required int durationSeconds,
    required Uint8List audioBytes,
    required String fileName,
    Message? replyTo,
  }) async {
    final myUserId = await _tokenStorage.getUserId();
    final attachment = await _api.postMultipartBytes(
      '/media/audio',
      fieldName: 'file',
      fileName: fileName,
      bytes: audioBytes,
      fields: {'duration_ms': '${durationSeconds * 1000}'},
    ) as Map<String, dynamic>;
    final raw = await _api.post(
      '/conversations/$chatId/messages',
      body: {
        'kind': 'voice',
        'attachment_id': attachment['id'],
        if (replyTo != null) 'reply_to_message_id': replyTo.id,
      },
    ) as Map<String, dynamic>;
    return _mapMessage(
      raw,
      myUserId: myUserId,
      memberNames: const {},
      explicitReply: replyTo,
    );
  }

  @override
  Future<Uint8List> getVoiceAudio(String attachmentId) =>
      _api.getBytes('/media/$attachmentId');

  @override
  Future<Message> editMessage({
    required String chatId,
    required String messageId,
    required String newText,
  }) async {
    final myUserId = await _tokenStorage.getUserId();
    final raw = await _api.patch(
      '/messages/$messageId',
      body: {'body': newText.trim()},
    ) as Map<String, dynamic>;
    return _mapMessage(raw, myUserId: myUserId, memberNames: const {});
  }

  @override
  Future<void> togglePinMessage({
    required String chatId,
    required String messageId,
  }) async {
    // Call PUT to pin; caller handles pin/unpin state via ConversationBloc.
    await _api.put('/messages/$messageId/pin');
  }

  Future<void> unpinMessage(String messageId) async {
    await _api.delete('/messages/$messageId/pin');
  }

  @override
  Future<void> deleteMessageForMe({
    required String chatId,
    required String messageId,
  }) async {
    await _api.delete(
      '/messages/$messageId',
      queryParameters: const {'for_everyone': 'false'},
    );
  }

  @override
  Future<void> deleteMessageForEveryone({
    required String chatId,
    required String messageId,
  }) async {
    await _api.delete(
      '/messages/$messageId',
      queryParameters: const {'for_everyone': 'true'},
    );
  }

  @override
  Future<void> forwardMessage({
    required Message message,
    required String targetChatId,
  }) async {
    await _api.post(
      '/conversations/$targetChatId/messages',
      body: {
        'kind': message.isVoice ? 'voice' : 'text',
        'body': message.text,
        'forwarded_from_message_id': message.id,
      },
    );
  }

  @override
  Future<List<GroupMember>> getGroupMembers(String chatId) async {
    final myUserId = await _tokenStorage.getUserId();
    final data = await _api.get(
      '/conversations/$chatId/members',
    ) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    return items.map((m) {
      final first = (m['first_name'] as String?) ?? '';
      final last = (m['last_name'] as String?) ?? '';
      final username = (m['username'] as String?) ?? '';
      final full = '$first $last'.trim();
      final role = (m['role'] as String?) ?? 'member';
      return GroupMember(
        id: m['id'] as String,
        fullName: full.isNotEmpty ? full : '@$username',
        username: username,
        bio: (m['bio'] as String?) ?? '',
        isAdmin: role == 'owner' || role == 'admin',
        isOnline: (m['is_online'] as bool?) ?? false,
        isCurrentUser: m['id'] == myUserId,
        lastSeenAt: DateTime.tryParse((m['last_seen_at'] as String?) ?? ''),
      );
    }).toList();
  }

  Message _mapMessage(
    Map<String, dynamic> raw, {
    required String? myUserId,
    required Map<String, String> memberNames,
    Map<String, dynamic>? replyTarget,
    Message? explicitReply,
  }) {
    final senderId = (raw['sender_id'] as String?) ?? '';
    final isMine = myUserId != null && senderId == myUserId;
    final senderName =
        memberNames[senderId] ?? (isMine ? 'Siz' : 'Foydalanuvchi');
    final kindStr = (raw['kind'] as String?) ?? 'text';
    final kind = (kindStr == 'voice' || kindStr == 'audio')
        ? MessageKind.voice
        : MessageKind.text;
    final isDeleted = raw['deleted_at'] != null;
    final isEdited = raw['edited_at'] != null;
    final createdAt =
        DateTime.tryParse((raw['created_at'] as String?) ?? '') ??
        DateTime.now();

    String? replySenderName = explicitReply?.senderName;
    String? replyPreview = explicitReply == null
        ? null
        : (explicitReply.isVoice
              ? AppStrings.voiceMessagePreview
              : explicitReply.text);

    if (replyTarget != null) {
      final rSenderId = (replyTarget['sender_id'] as String?) ?? '';
      replySenderName = memberNames[rSenderId] ?? 'Xabar';
      final rKind = (replyTarget['kind'] as String?) ?? 'text';
      replyPreview = (rKind == 'voice' || rKind == 'audio')
          ? AppStrings.voiceMessagePreview
          : ((replyTarget['body'] as String?) ?? AppStrings.deletedMessageText);
    }

    return Message(
      id: raw['id'] as String,
      chatId: (raw['conversation_id'] as String?) ?? '',
      senderId: senderId,
      senderName: senderName,
      isMine: isMine,
      createdAt: createdAt,
      kind: kind,
      text: isDeleted
          ? AppStrings.deletedMessageText
          : ((raw['body'] as String?) ?? ''),
      status: MessageStatus.sent,
      isEdited: isEdited,
      isDeletedForEveryone: isDeleted,
      replyToMessageId: raw['reply_to_message_id'] as String?,
      replyToSenderName: replySenderName,
      replyToPreview: replyPreview,
      forwardedFromName: raw['forwarded_from_message_id'] != null
          ? 'Xabar'
          : null,
      attachmentId: raw['attachment_id'] as String?,
      voiceDurationSeconds:
          ((raw['duration_ms'] as num?)?.toInt() ?? 0) ~/ 1000,
    );
  }
}
