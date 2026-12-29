import 'message.dart';

class MessagePage {
  const MessagePage({required this.items, required this.nextCursor});

  final List<Message> items;
  final String? nextCursor;
}
