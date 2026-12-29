import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists JWT access/refresh tokens and the signed-in user ID securely.
class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'leo_chat_access_token';
  static const _refreshTokenKey = 'leo_chat_refresh_token';
  static const _userIdKey = 'leo_chat_user_id';
  String _chatListCacheKey(String userId) => 'leo_chat_list_cache_$userId';

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String userId,
  }) async {
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
      _storage.write(key: _userIdKey, value: userId),
    ]);
  }

  Future<String?> getAccessToken() => _storage.read(key: _accessTokenKey);

  Future<String?> getRefreshToken() => _storage.read(key: _refreshTokenKey);

  Future<String?> getUserId() => _storage.read(key: _userIdKey);

  Future<String?> readChatListCache(String userId) =>
      _storage.read(key: _chatListCacheKey(userId));

  Future<void> writeChatListCache(String userId, String value) =>
      _storage.write(key: _chatListCacheKey(userId), value: value);

  Future<void> clear() async {
    final userId = await getUserId();
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
      _storage.delete(key: _userIdKey),
      if (userId != null) _storage.delete(key: _chatListCacheKey(userId)),
    ]);
  }
}
