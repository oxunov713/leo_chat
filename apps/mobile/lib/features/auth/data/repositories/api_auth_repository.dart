import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/auth_provider_type.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/telegram_auth_bridge.dart';

/// Real HTTP implementation of [AuthRepository] backed by `/api/v1/auth/*`
/// and `/api/v1/me`.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required ApiClient apiClient,
    required this._tokenStorage,
    required RealtimeService realtimeService,
  }) : _api = apiClient,
       _realtime = realtimeService;

  final ApiClient _api;
  final TokenStorage _tokenStorage;
  final RealtimeService _realtime;

  final _externalSignInController = StreamController<AuthUser>.broadcast();
  final _externalErrorController = StreamController<String>.broadcast();
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleEventSub;
  bool _googleInitialized = false;

  @override
  Stream<AuthUser> get externalSignIns => _externalSignInController.stream;

  @override
  Stream<String> get externalAuthErrors => _externalErrorController.stream;

  @override
  Future<void> initializeProviders() async {
    if (_googleInitialized || AppConfig.googleClientId.isEmpty) return;

    debugPrint(
      '[GoogleAuth] Initializing Google Sign-In; platform=${kIsWeb ? 'web' : 'native'}, '
      'clientId=${AppConfig.googleClientId}',
    );

    await GoogleSignIn.instance.initialize(
      clientId: kIsWeb
          ? AppConfig.googleClientId
          : (AppConfig.googleIosClientId.isEmpty
                ? null
                : AppConfig.googleIosClientId),
      serverClientId: kIsWeb ? null : AppConfig.googleClientId,
    );
    _googleInitialized = true;

    // On Web, GIS rendered button emits sign-in results via authenticationEvents.
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      _googleEventSub ??= GoogleSignIn.instance.authenticationEvents.listen(
        (event) async {
          if (event is GoogleSignInAuthenticationEventSignIn) {
            final idToken = event.user.authentication.idToken;
            if (idToken == null || idToken.isEmpty) {
              _externalErrorController.add(
                'Google ID token olinmadi. OAuth sozlamalarini tekshiring.',
              );
              return;
            }
            try {
              final user = await _postProviderToken(
                provider: 'google',
                providerToken: idToken,
                email: event.user.email,
              );
              _externalSignInController.add(user);
            } on AppFailure catch (e) {
              _externalErrorController.add(e.message);
            } catch (error) {
              _externalErrorController.add(
                'Google javobini qayta ishlashda xatolik: ${error.runtimeType}.',
              );
            }
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('[GoogleAuth] Authentication event stream error: $error');
          debugPrintStack(
            label: '[GoogleAuth] Authentication event stream stack',
            stackTrace: stackTrace,
          );
          _externalErrorController.add('Google SDK xatosi: $error');
        },
      );
    }
  }

  @override
  Future<AuthUser?> getCurrentUser() async {
    await initializeProviders();
    final accessToken = await _tokenStorage.getAccessToken();
    final refreshToken = await _tokenStorage.getRefreshToken();
    if ((accessToken == null || accessToken.isEmpty) &&
        (refreshToken == null || refreshToken.isEmpty)) {
      return null;
    }
    try {
      final json = await _api.get('/me') as Map<String, dynamic>;
      await _realtime.connect();
      return _mapUser(json, email: '');
    } on UnauthorizedFailure {
      await _tokenStorage.clear();
      return null;
    }
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim().toLowerCase();
    if (!trimmedEmail.contains('@') || password.isEmpty) {
      throw const ValidationFailure(AppStrings.invalidEmailError);
    }

    final data = await _api.post(
      '/auth/login',
      authenticated: false,
      body: {'email': trimmedEmail, 'password': password},
    ) as Map<String, dynamic>;

    return _persistAuthResponse(data, email: trimmedEmail);
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String username,
  }) async {
    final trimmedEmail = email.trim().toLowerCase();
    final trimmedFirst = firstName.trim();
    final trimmedLast = lastName.trim();
    final cleanUsername = username.trim().replaceAll('@', '').toLowerCase();

    if (trimmedFirst.isEmpty || cleanUsername.isEmpty) {
      throw const ValidationFailure(AppStrings.requiredFieldError);
    }
    if (!trimmedEmail.contains('@')) {
      throw const ValidationFailure(AppStrings.invalidEmailError);
    }
    if (password.length < 10) {
      throw const ValidationFailure(
        'Parol kamida 10 ta belgidan iborat bo‘lishi kerak.',
      );
    }

    final data = await _api.post(
      '/auth/register',
      authenticated: false,
      body: {
        'email': trimmedEmail,
        'password': password,
        'username': cleanUsername,
        'first_name': trimmedFirst,
        'last_name': trimmedLast,
      },
    ) as Map<String, dynamic>;

    return _persistAuthResponse(data, email: trimmedEmail);
  }

  @override
  Future<AuthUser> signInWithProvider(AuthProviderType provider) async {
    switch (provider) {
      case AuthProviderType.google:
        if (AppConfig.googleClientId.isEmpty) {
          throw const NotConfiguredFailure(
            'Google orqali kirish uchun GOOGLE_CLIENT_ID sozlanishi kerak.',
          );
        }
        await initializeProviders();
        if (!GoogleSignIn.instance.supportsAuthenticate()) {
          throw const NotConfiguredFailure(
            'Web brauzerda yuqoridagi Google tugmasidan foydalaning.',
          );
        }
        debugPrint('[GoogleAuth] Starting authenticate()');
        final account = await GoogleSignIn.instance.authenticate();
        debugPrint('[GoogleAuth] Google account returned; requesting ID token');
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw const UnauthorizedFailure(
            'Google ID token olinmadi. OAuth sozlamalarini tekshiring.',
          );
        }
        return _postProviderToken(
          provider: 'google',
          providerToken: idToken,
          email: account.email,
        );

      case AuthProviderType.telegram:
        if (AppConfig.telegramBotId.isEmpty) {
          throw const NotConfiguredFailure(
            'Telegram orqali kirish uchun TELEGRAM_BOT_ID sozlanishi kerak.',
          );
        }
        final credential = await obtainTelegramCredential(
          clientId: AppConfig.telegramBotId,
        );
        final idToken = credential.idToken;
        if (idToken != null && idToken.isNotEmpty) {
          return _postProviderToken(
            provider: 'telegram',
            providerToken: idToken,
            email: '',
            nonce: credential.nonce,
          );
        }
        final code = credential.code;
        final verifier = credential.codeVerifier;
        final redirectUri = credential.redirectUri;
        final nonce = credential.nonce;
        if (code == null ||
            verifier == null ||
            redirectUri == null ||
            nonce == null) {
          throw const UnauthorizedFailure(
            'Telegram login javobi to‘liq emas. Qayta urinib ko‘ring.',
          );
        }
        final data = await _api.post(
          '/auth/providers/telegram/exchange',
          authenticated: false,
          body: {
            'code': code,
            'code_verifier': verifier,
            'redirect_uri': redirectUri,
            'nonce': nonce,
          },
        ) as Map<String, dynamic>;
        return _persistAuthResponse(data, email: '');

      case AuthProviderType.apple:
      case AuthProviderType.facebook:
      case AuthProviderType.email:
        throw const NotConfiguredFailure(AppStrings.providerNotConfiguredNote);
    }
  }

  Future<AuthUser> _postProviderToken({
    required String provider,
    required String providerToken,
    required String email,
    String? nonce,
  }) async {
    final data = await _api.post(
      '/auth/providers/$provider',
      authenticated: false,
      body: {
        'provider_token': providerToken,
        if (nonce != null && nonce.isNotEmpty) 'nonce': nonce,
      },
    ) as Map<String, dynamic>;

    return _persistAuthResponse(data, email: email);
  }

  @override
  Future<void> signOut() async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    try {
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _api.post(
          '/auth/logout',
          authenticated: false,
          body: {'refresh_token': refreshToken},
        );
      }
    } catch (_) {
      // Clear local session even if network logout fails.
    } finally {
      await _realtime.disconnect();
      await _tokenStorage.clear();
    }
  }

  Future<AuthUser> _persistAuthResponse(
    Map<String, dynamic> data, {
    required String email,
  }) async {
    final userValue = data['user'];
    final accessValue = data['access_token'];
    final refreshValue = data['refresh_token'];
    if (userValue is! Map<String, dynamic> ||
        accessValue is! String ||
        accessValue.isEmpty ||
        refreshValue is! String ||
        refreshValue.isEmpty ||
        userValue['id'] is! String) {
      throw const ApiFailure(
        'Server login javobida foydalanuvchi yoki token ma’lumoti yetishmayapti.',
        code: 'invalid_auth_response',
      );
    }
    final userMap = userValue;
    final accessToken = accessValue;
    final refreshToken = refreshValue;
    final userId = userMap['id'] as String;

    await _tokenStorage.saveSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: userId,
    );
    await _realtime.connect();
    return _mapUser(userMap, email: email);
  }

  AuthUser _mapUser(Map<String, dynamic> json, {required String email}) {
    return AuthUser(
      id: json['id'] as String,
      email: email,
      firstName: (json['first_name'] as String?) ?? '',
      lastName: (json['last_name'] as String?) ?? '',
      username: (json['username'] as String?) ?? '',
      bio: (json['bio'] as String?) ?? '',
      avatarUrl: json['avatar_url'] as String?,
    );
  }
}
