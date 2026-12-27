import '../../../../core/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../domain/entities/auth_provider_type.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

/// Local mock implementation of [AuthRepository] for UI preview and testing.
class MockAuthRepository implements AuthRepository {
  AuthUser? _currentUser;

  @override
  Future<void> initializeProviders() async {}

  @override
  Stream<AuthUser> get externalSignIns => const Stream.empty();

  @override
  Stream<String> get externalAuthErrors => const Stream.empty();

  @override
  Future<AuthUser?> getCurrentUser() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _currentUser;
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));

    final trimmedEmail = email.trim();
    if (!trimmedEmail.contains('@') || !trimmedEmail.contains('.')) {
      throw const ValidationFailure(AppStrings.invalidEmailError);
    }
    if (password.length < 6) {
      throw const ValidationFailure(AppStrings.shortPasswordError);
    }

    _currentUser = AuthUser(
      id: 'me',
      email: trimmedEmail,
      firstName: 'Amir',
      lastName: 'Karimov',
      username: 'amir_k',
      bio: 'Toshkent • Flutter & Go',
    );
    return _currentUser!;
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String username,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));

    if (firstName.trim().isEmpty ||
        lastName.trim().isEmpty ||
        username.trim().isEmpty) {
      throw const ValidationFailure(AppStrings.requiredFieldError);
    }
    if (!email.trim().contains('@')) {
      throw const ValidationFailure(AppStrings.invalidEmailError);
    }
    if (password.length < 6) {
      throw const ValidationFailure(AppStrings.shortPasswordError);
    }

    _currentUser = AuthUser(
      id: 'me',
      email: email.trim(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      username: username.trim().replaceAll('@', ''),
    );
    return _currentUser!;
  }

  @override
  Future<AuthUser> signInWithProvider(AuthProviderType provider) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final isConfigured =
        AppConfig.isBackendConfigured &&
        AppConfig.isSocialProviderConfigured(provider.configKey);

    if (!isConfigured) {
      throw const NotConfiguredFailure(AppStrings.providerNotConfiguredNote);
    }

    // Placeholder until real OAuth + OpenAPI adapter is implemented.
    throw const NotConfiguredFailure(AppStrings.providerNotConfiguredNote);
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _currentUser = null;
  }
}
