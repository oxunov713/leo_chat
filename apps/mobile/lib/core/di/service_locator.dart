import '../../features/auth/data/repositories/api_auth_repository.dart';
import '../../features/auth/data/repositories/mock_auth_repository.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/call/data/repositories/api_call_repository.dart';
import '../../features/call/data/repositories/mock_call_repository.dart';
import '../../features/call/data/services/call_alert_service.dart';
import '../../features/call/domain/repositories/call_repository.dart';
import '../../features/chat_list/data/repositories/api_chat_list_repository.dart';
import '../../features/chat_list/data/repositories/mock_chat_list_repository.dart';
import '../../features/chat_list/domain/repositories/chat_list_repository.dart';
import '../../features/conversation/data/repositories/api_conversation_repository.dart';
import '../../features/conversation/data/repositories/mock_conversation_repository.dart';
import '../../features/conversation/domain/repositories/conversation_repository.dart';
import '../../features/profile/data/repositories/api_profile_repository.dart';
import '../../features/profile/data/repositories/mock_profile_repository.dart';
import '../../features/profile/domain/repositories/profile_repository.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/realtime_service.dart';
import '../services/push_token_service.dart';
import '../storage/token_storage.dart';

/// Central dependency locator switching cleanly between local mock repositories
/// (`USE_MOCK_DATA=true`) and real HTTP/WebSocket repositories (`USE_MOCK_DATA=false`).
class ServiceLocator {
  const ServiceLocator._();

  static final TokenStorage tokenStorage = TokenStorage();
  static final ApiClient apiClient = ApiClient(tokenStorage: tokenStorage);
  static final PushTokenService pushTokenService = PushTokenService(
    apiClient: apiClient,
  );
  static final RealtimeService realtimeService = RealtimeService(
    tokenStorage: tokenStorage,
    apiClient: apiClient,
  );

  static final AuthRepository authRepository = AppConfig.useMockData
      ? MockAuthRepository()
      : ApiAuthRepository(
          apiClient: apiClient,
          tokenStorage: tokenStorage,
          realtimeService: realtimeService,
        );

  static final ProfileRepository profileRepository = AppConfig.useMockData
      ? MockProfileRepository()
      : ApiProfileRepository(apiClient: apiClient);

  static final ChatListRepository chatListRepository = AppConfig.useMockData
      ? MockChatListRepository()
      : ApiChatListRepository(apiClient: apiClient, tokenStorage: tokenStorage);

  static final ConversationRepository conversationRepository =
      AppConfig.useMockData
      ? MockConversationRepository()
      : ApiConversationRepository(
          apiClient: apiClient,
          tokenStorage: tokenStorage,
        );

  static final CallRepository callRepository = AppConfig.useMockData
      ? MockCallRepository()
      : ApiCallRepository(apiClient: apiClient);

  static final CallAlertService callAlertService = CallAlertService();
}
