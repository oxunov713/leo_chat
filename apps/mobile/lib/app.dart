import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/service_locator.dart';
import 'core/l10n/app_strings.dart';
import 'core/navigation/main_tab_scaffold.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/ios_loading_state.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/screens/welcome_screen.dart';
import 'features/call/domain/entities/call_types.dart';
import 'features/call/presentation/bloc/call_bloc.dart';
import 'features/call/presentation/bloc/call_state.dart';
import 'features/call/presentation/screens/active_call_screen.dart';
import 'features/call/presentation/screens/incoming_call_screen.dart';
import 'features/chat_list/presentation/bloc/chat_list_bloc.dart';
import 'features/profile/presentation/bloc/profile_bloc.dart';

class LeoChatApp extends StatelessWidget {
  const LeoChatApp({super.key, this.authRepository});

  final AuthRepository? authRepository;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) {
            final authBloc = AuthBloc(
              authRepository: authRepository ?? ServiceLocator.authRepository,
              beforeSignOut:
                  ServiceLocator.pushTokenService.unregisterCurrentDevice,
            )..add(const AuthCheckRequested());
            ServiceLocator.apiClient.onSessionExpired = () {
              authBloc.add(const AuthSignOutRequested());
            };
            return authBloc;
          },
        ),
        BlocProvider(
          create: (_) =>
              ProfileBloc(profileRepository: ServiceLocator.profileRepository),
        ),
        BlocProvider(
          create: (_) => ChatListBloc(
            chatListRepository: ServiceLocator.chatListRepository,
            realtimeService: ServiceLocator.realtimeService,
            tokenStorage: ServiceLocator.tokenStorage,
          ),
        ),
        BlocProvider(
          create: (_) => CallBloc(
            callRepository: ServiceLocator.callRepository,
            realtimeService: ServiceLocator.realtimeService,
            callAlertService: ServiceLocator.callAlertService,
          ),
        ),
      ],
      child: CupertinoApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(),
        home: const _RootGate(),
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    return BlocListener<CallBloc, CallState>(
      listenWhen: (previous, current) =>
          current.errorMessage != null &&
          current.errorMessage != previous.errorMessage,
      listener: (context, state) {
        final message = state.errorMessage;
        if (message == null) return;
        showCupertinoDialog<void>(
          context: context,
          builder: (dialogContext) => CupertinoAlertDialog(
            title: const Text(AppStrings.errorTitle),
            content: Text(message),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text(AppStrings.ok),
              ),
            ],
          ),
        );
      },
      child: Stack(
        children: [
          BlocConsumer<AuthBloc, AuthState>(
            listenWhen: (previous, current) =>
                previous.status != AuthStatus.authenticated &&
                current.status == AuthStatus.authenticated,
            listener: (_, _) {
              ServiceLocator.callAlertService.requestNotificationPermission();
              ServiceLocator.pushTokenService.registerCurrentDevice();
            },
            builder: (context, state) {
              if (state.status == AuthStatus.initial ||
                  state.status == AuthStatus.loading) {
                return const CupertinoPageScaffold(child: IosLoadingState());
              }
              if (state.status == AuthStatus.authenticated) {
                return const MainTabScaffold();
              }
              return const WelcomeScreen();
            },
          ),
          BlocBuilder<CallBloc, CallState>(
            builder: (context, callState) {
              final session = callState.session;
              if (session == null || session.status == CallStatus.ended) {
                return const SizedBox.shrink();
              }
              if (session.status == CallStatus.incoming) {
                return IncomingCallScreen(session: session);
              }
              return ActiveCallScreen(session: session);
            },
          ),
        ],
      ),
    );
  }
}
