import '../entities/auth_provider_type.dart';
import '../entities/auth_user.dart';

/// Domain contract for authentication operations.
abstract interface class AuthRepository {
  Future<AuthUser?> getCurrentUser();

  Future<void> initializeProviders();

  Stream<AuthUser> get externalSignIns;

  Stream<String> get externalAuthErrors;

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String username,
  });

  Future<AuthUser> signInWithProvider(AuthProviderType provider);

  Future<void> signOut();
}
