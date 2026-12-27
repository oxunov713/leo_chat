import '../config/app_config.dart';
import '../../features/auth/data/repositories/google_auth_repository.dart';
import '../../features/auth/data/repositories/mock_auth_repository.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/call/data/repositories/mock_call_repository.dart';
import '../../features/call/domain/repositories/call_repository.dart';
import '../../features/chat_list/data/repositories/mock_chat_list_repository.dart';
import '../../features/chat_list/domain/repositories/chat_list_repository.dart';
import '../../features/conversation/data/repositories/mock_conversation_repository.dart';
import '../../features/conversation/domain/repositories/conversation_repository.dart';
import '../../features/profile/data/repositories/mock_profile_repository.dart';
import '../../features/profile/domain/repositories/profile_repository.dart';

/// Simple dependency locator providing repository implementations.
class ServiceLocator {
  const ServiceLocator._();

  static final AuthRepository authRepository = AppConfig.useMockData
      ? MockAuthRepository()
      : GoogleAuthRepository();
  static final ProfileRepository profileRepository = MockProfileRepository();
  static final ChatListRepository chatListRepository = MockChatListRepository();
  static final ConversationRepository conversationRepository =
      MockConversationRepository();
  static final CallRepository callRepository = MockCallRepository();
}
