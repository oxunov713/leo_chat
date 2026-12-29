import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required this._authRepository, this.beforeSignOut})
    : super(const AuthState()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthSignInSubmitted>(_onSignInSubmitted);
    on<AuthRegisterSubmitted>(_onRegisterSubmitted);
    on<AuthProviderSignInRequested>(_onProviderSignInRequested);
    on<AuthSignOutRequested>(_onSignOutRequested);
    on<AuthErrorCleared>(_onErrorCleared);
    on<AuthExternalSignInSucceeded>(_onExternalSignInSucceeded);
    on<AuthExternalErrorOccurred>(_onExternalErrorOccurred);

    _externalUserSub = _authRepository.externalSignIns.listen((user) {
      add(AuthExternalSignInSucceeded(user));
    });
    _externalErrorSub = _authRepository.externalAuthErrors.listen((message) {
      add(AuthExternalErrorOccurred(message));
    });
  }

  final AuthRepository _authRepository;
  final Future<void> Function()? beforeSignOut;
  StreamSubscription<AuthUser>? _externalUserSub;
  StreamSubscription<String>? _externalErrorSub;

  Future<void> _onCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    try {
      final user = await _authRepository.getCurrentUser();
      if (user != null) {
        emit(state.copyWith(status: AuthStatus.authenticated, user: user));
      } else {
        emit(state.copyWith(status: AuthStatus.unauthenticated));
      }
    } on AppFailure catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: AppStrings.unknownError,
        ),
      );
    }
  }

  Future<void> _onSignInSubmitted(
    AuthSignInSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      final user = await _authRepository.signInWithEmail(
        email: event.email,
        password: event.password,
      );
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          isSubmitting: false,
        ),
      );
    } on AppFailure catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
          isSubmitting: false,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: AppStrings.unknownError,
          isSubmitting: false,
        ),
      );
    }
  }

  Future<void> _onRegisterSubmitted(
    AuthRegisterSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      final user = await _authRepository.registerWithEmail(
        email: event.email,
        password: event.password,
        firstName: event.firstName,
        lastName: event.lastName,
        username: event.username,
      );
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          isSubmitting: false,
        ),
      );
    } on AppFailure catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
          isSubmitting: false,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: AppStrings.unknownError,
          isSubmitting: false,
        ),
      );
    }
  }

  Future<void> _onProviderSignInRequested(
    AuthProviderSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      final user = await _authRepository.signInWithProvider(event.provider);
      emit(
        state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          isSubmitting: false,
        ),
      );
    } on AppFailure catch (e) {
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
          isSubmitting: false,
        ),
      );
    } on GoogleSignInException catch (error, stackTrace) {
      debugPrint(
        '[GoogleAuth] GoogleSignInException: '
        'code=${error.code}, description=${error.description}, error=$error',
      );
      debugPrintStack(
        label: '[GoogleAuth] Google sign-in stack',
        stackTrace: stackTrace,
      );
      final description = error.description ?? error.toString();
      final message = description.contains('28444')
          ? 'Google Android OAuth sozlamasi mos emas. GOOGLE_CLIENT_ID sifatida Web application client ID bering; Android OAuth client esa uz.leochat.leo_chat package va o‘rnatilgan build imzosining SHA-1 qiymatiga mos bo‘lsin.'
          : 'Google sign-in failed: ${error.code} — $description';
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: message,
          isSubmitting: false,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('[GoogleAuth] Provider login exception: $error');
      debugPrintStack(
        label: '[GoogleAuth] Provider login stack',
        stackTrace: stackTrace,
      );
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: 'Provider login xatosi: $error. Qayta urinib ko‘ring.',
          isSubmitting: false,
        ),
      );
    }
  }

  Future<void> _onSignOutRequested(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await beforeSignOut?.call();
    await _authRepository.signOut();
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }

  void _onErrorCleared(AuthErrorCleared event, Emitter<AuthState> emit) {
    emit(state.copyWith(clearError: true));
  }

  void _onExternalSignInSucceeded(
    AuthExternalSignInSucceeded event,
    Emitter<AuthState> emit,
  ) {
    emit(
      state.copyWith(
        status: AuthStatus.authenticated,
        user: event.user,
        isSubmitting: false,
        clearError: true,
      ),
    );
  }

  void _onExternalErrorOccurred(
    AuthExternalErrorOccurred event,
    Emitter<AuthState> emit,
  ) {
    emit(
      state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: event.message,
        isSubmitting: false,
      ),
    );
  }

  @override
  Future<void> close() {
    _externalUserSub?.cancel();
    _externalErrorSub?.cancel();
    return super.close();
  }
}
