import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../domain/entities/auth_provider_type.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import 'mock_auth_repository.dart';

/// Uses Google for provider sign-in and keeps the remaining preview auth flows.
class GoogleAuthRepository implements AuthRepository {
  GoogleAuthRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  final MockAuthRepository _previewAuth = MockAuthRepository();
  final GoogleSignIn _google = GoogleSignIn.instance;
  bool _googleInitialized = false;
  AuthUser? _currentUser;
  String? _refreshToken;

  Future<void> _initializeGoogle() async {
    if (_googleInitialized) return;
    if (AppConfig.googleClientId.isEmpty) {
      throw const NotConfiguredFailure(AppStrings.providerNotConfiguredNote);
    }
    await _google.initialize(
      clientId: AppConfig.googleIosClientId.isEmpty
          ? null
          : AppConfig.googleIosClientId,
      serverClientId: AppConfig.googleClientId,
    );
    _googleInitialized = true;
  }

  @override
  Future<void> initializeProviders() => _initializeGoogle();

  @override
  Stream<AuthUser> get externalSignIns => const Stream.empty();

  @override
  Stream<String> get externalAuthErrors => const Stream.empty();

  @override
  Future<AuthUser?> getCurrentUser() async => _currentUser;

  @override
  Future<AuthUser> signInWithProvider(AuthProviderType provider) async {
    if (provider != AuthProviderType.google) {
      throw const NotConfiguredFailure(AppStrings.providerNotConfiguredNote);
    }
    if (AppConfig.apiBaseUrl.isEmpty || AppConfig.googleClientId.isEmpty) {
      throw const NotConfiguredFailure(AppStrings.providerNotConfiguredNote);
    }

    await _initializeGoogle();
    final account = await _google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const NetworkFailure(
        'Google ID token olinmadi. Google client sozlamalarini tekshiring.',
      );
    }

    final uri = Uri.parse(
      '${AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '')}/api/v1/auth/providers/google',
    );
    final response = await _client.post(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'provider_token': idToken}),
    );

    final Map<String, dynamic> payload;
    try {
      payload = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw const NetworkFailure('Backend javobini o‘qib bo‘lmadi.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload['message'] as String?;
      throw NetworkFailure(
        message ?? 'Google orqali kirish amalga oshmadi.',
        code: payload['code'] as String?,
      );
    }

    final user = payload['user'] as Map<String, dynamic>?;
    if (user == null) {
      throw const NetworkFailure(
        'Backend foydalanuvchi ma’lumotini qaytarmadi.',
      );
    }
    _refreshToken = payload['refresh_token'] as String?;
    _currentUser = AuthUser(
      id: user['id'] as String? ?? '',
      email: account.email,
      firstName: user['first_name'] as String? ?? '',
      lastName: user['last_name'] as String? ?? '',
      username: user['username'] as String? ?? '',
      bio: user['bio'] as String? ?? '',
      avatarUrl: user['avatar_url'] as String?,
    );
    return _currentUser!;
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) => _previewAuth.signInWithEmail(email: email, password: password);

  @override
  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String username,
  }) => _previewAuth.registerWithEmail(
    email: email,
    password: password,
    firstName: firstName,
    lastName: lastName,
    username: username,
  );

  @override
  Future<void> signOut() async {
    final refreshToken = _refreshToken;
    if (refreshToken != null && AppConfig.apiBaseUrl.isNotEmpty) {
      final uri = Uri.parse(
        '${AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '')}/api/v1/auth/logout',
      );
      await _client.post(
        uri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      );
    }
    await _google.signOut();
    _currentUser = null;
    _refreshToken = null;
  }
}
