import 'dart:typed_data';

import '../../../../core/l10n/app_strings.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/message.dart';
import '../../domain/entities/message_page.dart';
import '../../domain/entities/message_status.dart';
import '../../domain/repositories/conversation_repository.dart';

/// Local mock implementation of [ConversationRepository].
class MockConversationRepository implements ConversationRepository {
  final Map<String, List<Message>> _messagesByChat = {
    'chat_1': [
      Message(
        id: 'm1',
        chatId: 'chat_1',
        senderId: 'u_madina',
        senderName: 'Madina Alimova',
        isMine: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 20)),
        kind: MessageKind.text,
        text: 'Salom Amir! Bugun loyiha bo‘yicha gaplashib olamizmi?',
        status: MessageStatus.read,
        isPinned: true,
      ),
      Message(
        id: 'm2',
        chatId: 'chat_1',
        senderId: 'me',
        senderName: 'Amir Karimov',
        isMine: true,
        createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
        kind: MessageKind.text,
        text: 'Albatta, soat 15:00 menga juda qulay.',
        status: MessageStatus.read,
        replyToMessageId: 'm1',
        replyToSenderName: 'Madina Alimova',
        replyToPreview: 'Salom Amir! Bugun loyiha bo‘yicha gaplashib olamizmi?',
      ),
      Message(
        id: 'm3',
        chatId: 'chat_1',
        senderId: 'u_madina',
        senderName: 'Madina Alimova',
        isMine: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 8)),
        kind: MessageKind.voice,
        voiceDurationSeconds: 14,
        status: MessageStatus.read,
      ),
      Message(
        id: 'm4',
        chatId: 'chat_1',
        senderId: 'u_madina',
        senderName: 'Madina Alimova',
        isMine: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 4)),
        kind: MessageKind.text,
        text: 'Assalomu alaykum! Uchrashuv soat 15:00 da.',
        status: MessageStatus.delivered,
      ),
    ],
    'chat_2': [
      Message(
        id: 'g1',
        chatId: 'chat_2',
        senderId: 'u_sardor',
        senderName: 'Sardorbek',
        isMine: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 45)),
        kind: MessageKind.text,
        text: 'Hammaga salom! Yangi dizayn maketlarini yukladim.',
        status: MessageStatus.read,
        isPinned: true,
      ),
      Message(
        id: 'g2',
        chatId: 'chat_2',
        senderId: 'me',
        senderName: 'Amir Karimov',
        isMine: true,
        createdAt: DateTime.now().subtract(const Duration(minutes: 32)),
        kind: MessageKind.text,
        text: 'Ajoyib, hozir ko‘rib chiqaman!',
        status: MessageStatus.read,
      ),
    ],
  };

  int _counter = 100;

  @override
  Future<MessagePage> getMessages(String chatId, {String? before}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return MessagePage(
      items: List<Message>.from(_messagesByChat[chatId] ?? const []),
      nextCursor: null,
    );
  }

  @override
  Future<Message> sendTextMessage({
    required String chatId,
    required String text,
    Message? replyTo,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _counter++;
    final message = Message(
      id: 'm_$_counter',
      chatId: chatId,
      senderId: 'me',
      senderName: 'Amir Karimov',
      isMine: true,
      createdAt: DateTime.now(),
      kind: MessageKind.text,
      text: text.trim(),
      status: MessageStatus.delivered,
      replyToMessageId: replyTo?.id,
      replyToSenderName: replyTo?.senderName,
      replyToPreview: replyTo == null
          ? null
          : (replyTo.isVoice ? AppStrings.voiceMessagePreview : replyTo.text),
    );
    _messagesByChat.putIfAbsent(chatId, () => []).add(message);
    return message;
  }

  @override
  Future<Message> sendVoiceMessage({
    required String chatId,
    required int durationSeconds,
    required Uint8List audioBytes,
    required String fileName,
    Message? replyTo,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _counter++;
    final message = Message(
      id: 'm_$_counter',
      chatId: chatId,
      senderId: 'me',
      senderName: 'Amir Karimov',
      isMine: true,
      createdAt: DateTime.now(),
      kind: MessageKind.voice,
      voiceDurationSeconds: durationSeconds < 1 ? 1 : durationSeconds,
      status: MessageStatus.delivered,
      replyToMessageId: replyTo?.id,
      replyToSenderName: replyTo?.senderName,
      replyToPreview: replyTo == null
          ? null
          : (replyTo.isVoice ? AppStrings.voiceMessagePreview : replyTo.text),
    );
    _messagesByChat.putIfAbsent(chatId, () => []).add(message);
    return message;
  }

  @override
  Future<Uint8List> getVoiceAudio(String attachmentId) async => Uint8List(0);

  @override
  Future<Message> editMessage({
    required String chatId,
    required String messageId,
    required String newText,
  }) async {
    final list = _messagesByChat[chatId];
    if (list == null) {
      throw StateError('Chat not found');
    }
    final idx = list.indexWhere((m) => m.id == messageId);
    if (idx == -1) {
      throw StateError('Message not found');
    }
    final updated = list[idx].copyWith(text: newText.trim(), isEdited: true);
    list[idx] = updated;
    return updated;
  }

  @override
  Future<void> togglePinMessage({
    required String chatId,
    required String messageId,
  }) async {
    final list = _messagesByChat[chatId];
    if (list == null) return;
    for (var i = 0; i < list.length; i++) {
      if (list[i].id == messageId) {
        list[i] = list[i].copyWith(isPinned: !list[i].isPinned);
      } else if (list[i].isPinned) {
        list[i] = list[i].copyWith(isPinned: false);
      }
    }
  }

  @override
  Future<void> deleteMessageForMe({
    required String chatId,
    required String messageId,
  }) async {
    _messagesByChat[chatId]?.removeWhere((m) => m.id == messageId);
  }

  @override
  Future<void> deleteMessageForEveryone({
    required String chatId,
    required String messageId,
  }) async {
    final list = _messagesByChat[chatId];
    if (list == null) return;
    final idx = list.indexWhere((m) => m.id == messageId);
    if (idx != -1) {
      list[idx] = list[idx].copyWith(
        isDeletedForEveryone: true,
        isPinned: false,
        text: AppStrings.deletedMessageText,
      );
    }
  }

  @override
  Future<void> forwardMessage({
    required Message message,
    required String targetChatId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _counter++;
    final forwarded = Message(
      id: 'm_$_counter',
      chatId: targetChatId,
      senderId: 'me',
      senderName: 'Amir Karimov',
      isMine: true,
      createdAt: DateTime.now(),
      kind: message.kind,
      text: message.text,
      voiceDurationSeconds: message.voiceDurationSeconds,
      status: MessageStatus.delivered,
      forwardedFromName: message.senderName,
    );
    _messagesByChat.putIfAbsent(targetChatId, () => []).add(forwarded);
  }

  @override
  Future<List<GroupMember>> getGroupMembers(String chatId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return const [
      GroupMember(
        id: 'me',
        fullName: 'Amir Karimov',
        username: 'amir_k',
        isAdmin: true,
        isOnline: true,
      ),
      GroupMember(
        id: 'u_sardor',
        fullName: 'Sardorbek Valiyev',
        username: 'sardor_v',
        isAdmin: true,
        isOnline: true,
      ),
      GroupMember(
        id: 'u_madina',
        fullName: 'Madina Alimova',
        username: 'madina_a',
        isOnline: true,
      ),
      GroupMember(
        id: 'u_dilnoza',
        fullName: 'Dilnoza Saidova',
        username: 'dilnoza_s',
        isOnline: false,
      ),
    ];
  }

  @override
  Future<void> markAsRead({
    required String chatId,
    required String messageId,
  }) async {}
}
