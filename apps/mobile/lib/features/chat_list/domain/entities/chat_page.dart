import 'chat_summary.dart';

class ChatPage {
  const ChatPage({required this.items, required this.nextCursor});

  final List<ChatSummary> items;
  final String? nextCursor;
}
