import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../error/app_failure.dart';
import '../storage/token_storage.dart';

/// HTTP client for `/api/v1` endpoints with automatic Bearer injection
/// and refresh-token rotation on 401 responses.
class ApiClient {
  ApiClient({
    required this._tokenStorage,
    http.Client? httpClient,
    this._onSessionExpired,
  }) : _http = httpClient ?? http.Client();

  final TokenStorage _tokenStorage;
  final http.Client _http;
  void Function()? _onSessionExpired;

  Completer<bool>? _refreshCompleter;

  set onSessionExpired(void Function()? callback) {
    _onSessionExpired = callback;
  }

  Uri _uri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse(
      '${AppConfig.normalizedApiBaseUrl}/api/v1$normalizedPath',
    );
    if (queryParameters == null || queryParameters.isEmpty) {
      return base;
    }
    return base.replace(queryParameters: queryParameters);
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) => _send(
    'GET',
    path,
    queryParameters: queryParameters,
    authenticated: authenticated,
  );

  Future<Uint8List> getBytes(String path) async {
    final headers = <String, String>{'Accept': '*/*'};
    final token = await _tokenStorage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    try {
      final response = await _http
          .get(_uri(path), headers: headers)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      }
      throw _parseError(response);
    } on TimeoutException {
      throw const NetworkFailure(
        'Server javob bermadi (vaqt tugadi). Internetni tekshiring.',
      );
    } on AppFailure {
      rethrow;
    } catch (error) {
      debugPrint('[ApiClient] GET bytes $path failed: $error');
      throw const NetworkFailure(
        'Audio faylni yuklab bo‘lmadi. Internetni tekshiring.',
      );
    }
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) => _send(
    'POST',
    path,
    body: body,
    queryParameters: queryParameters,
    authenticated: authenticated,
  );

  Future<dynamic> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) => _send('PATCH', path, body: body, authenticated: authenticated);

  Future<dynamic> put(String path, {Object? body, bool authenticated = true}) =>
      _send('PUT', path, body: body, authenticated: authenticated);

  Future<dynamic> delete(
    String path, {
    Object? body,
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) => _send(
    'DELETE',
    path,
    body: body,
    queryParameters: queryParameters,
    authenticated: authenticated,
  );

  Future<dynamic> postMultipartBytes(
    String path, {
    required String fieldName,
    required String fileName,
    required Uint8List bytes,
    Map<String, String> fields = const {},
  }) async {
    final request = http.MultipartRequest('POST', _uri(path));
    request.headers['Accept'] = 'application/json';
    final token = await _tokenStorage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.fields.addAll(fields);
    request.files.add(
      http.MultipartFile.fromBytes(fieldName, bytes, filename: fileName),
    );
    try {
      final streamed = await _http
          .send(request)
          .timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isEmpty) return null;
        return jsonDecode(response.body);
      }
      throw _parseError(response);
    } on TimeoutException {
      throw const NetworkFailure(
        'Server javob bermadi (vaqt tugadi). Internetni tekshiring.',
      );
    } on AppFailure {
      rethrow;
    } catch (error) {
      debugPrint('[ApiClient] multipart POST $path failed: $error');
      throw const NetworkFailure(
        'Tarmoqqa ulanib bo‘lmadi. Internet aloqasini tekshiring.',
      );
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? queryParameters,
    bool authenticated = true,
    bool allowRefresh = true,
  }) async {
    final uri = _uri(path, queryParameters);
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    if (authenticated) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    http.Response response;
    try {
      final encodedBody = body != null ? jsonEncode(body) : null;
      response = switch (method) {
        'GET' =>
          await _http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 15)),
        'POST' =>
          await _http
              .post(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15)),
        'PATCH' =>
          await _http
              .patch(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15)),
        'PUT' =>
          await _http
              .put(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15)),
        'DELETE' =>
          await _http
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15)),
        _ => throw UnexpectedFailure('Unsupported HTTP method: $method'),
      };
    } on TimeoutException {
      throw const NetworkFailure(
        'Server javob bermadi (vaqt tugadi). Internetni tekshiring.',
      );
    } catch (error) {
      debugPrint('[ApiClient] $method $uri failed: $error');
      throw NetworkFailure(
        kIsWeb
            ? 'API serverga ulanib bo‘lmadi. Sayt domeni backend CORS_ALLOWED_ORIGINS ro‘yxatida borligini tekshiring.'
            : 'Tarmoqqa ulanib bo‘lmadi. Internet aloqasini tekshiring.',
      );
    }

    if (response.statusCode == 401 && authenticated && allowRefresh) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        return _send(
          method,
          path,
          body: body,
          queryParameters: queryParameters,
          authenticated: authenticated,
          allowRefresh: false,
        );
      }
      await _tokenStorage.clear();
      _onSessionExpired?.call();
      throw const UnauthorizedFailure(
        'Sessiya muddati tugadi. Qaytadan kiring.',
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }

    throw _parseError(response);
  }

  Future<bool> _tryRefresh() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }
    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await _tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }

      final uri = _uri('/auth/refresh');
      final response = await _http
          .post(
            uri,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'refresh_token': refreshToken}),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>;
        await _tokenStorage.saveSession(
          accessToken: data['access_token'] as String,
          refreshToken: data['refresh_token'] as String,
          userId: user['id'] as String,
        );
        completer.complete(true);
        return true;
      }
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  AppFailure _parseError(http.Response response) {
    String? code;
    String? message;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic>) {
          code = err['code'] as String?;
          message = err['message'] as String?;
        } else if (err is String && err.isNotEmpty) {
          message = err;
        } else {
          code = decoded['code'] as String?;
          message = decoded['message'] as String?;
        }
      }
    } catch (_) {
      // Ignore non-JSON error body
    }

    if (response.statusCode == 401) {
      return UnauthorizedFailure(
        message ?? _fallbackResponseMessage(response, '401 ruxsat rad etildi.'),
        code: code,
      );
    }
    if (code == 'provider_not_configured' || response.statusCode == 503) {
      return NotConfiguredFailure(
        message ?? 'Bu xizmat serverda hali sozlanmagan.',
        code: code,
      );
    }
    return ApiFailure(
      message ??
          _fallbackResponseMessage(
            response,
            'Server xatosi (${response.statusCode}).',
          ),
      code: code,
      statusCode: response.statusCode,
    );
  }

  String _fallbackResponseMessage(http.Response response, String fallback) {
    final body = response.body.trim();
    if (body.isEmpty || body.startsWith('<')) return fallback;
    return body.length <= 240 ? body : '${body.substring(0, 240)}…';
  }
}
