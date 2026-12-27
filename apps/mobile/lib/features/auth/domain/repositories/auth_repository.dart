import '../entities/auth_provider_type.dart';
import '../entities/auth_user.dart';

/// Domain contract for authentication operations.
///
/// Real HTTP/OAuth adapters will implement this interface once
/// `docs/openapi.yaml` is available.
abstract interface class AuthRepository {
  Future<AuthUser?> getCurrentUser();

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
