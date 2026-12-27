import '../entities/group_member.dart';
import '../entities/message.dart';

/// Domain contract for conversation messages and group details.
abstract interface class ConversationRepository {
  Future<List<Message>> getMessages(String chatId);

  Future<Message> sendTextMessage({
    required String chatId,
    required String text,
    Message? replyTo,
  });

  Future<Message> sendVoiceMessage({
    required String chatId,
    required int durationSeconds,
    Message? replyTo,
  });

  Future<Message> editMessage({
    required String chatId,
    required String messageId,
    required String newText,
  });

  Future<void> togglePinMessage({
    required String chatId,
    required String messageId,
  });

  Future<void> deleteMessageForMe({
    required String chatId,
    required String messageId,
  });

  Future<void> deleteMessageForEveryone({
    required String chatId,
    required String messageId,
  });

  Future<void> forwardMessage({
    required Message message,
    required String targetChatId,
  });

  Future<List<GroupMember>> getGroupMembers(String chatId);
}
