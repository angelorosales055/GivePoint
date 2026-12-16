import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenStorage {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();

  Future<String?> readRefreshToken() async => null;
  Future<void> writeRefreshToken(String token) async {}
  Future<void> deleteRefreshToken() async {}
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'givepoint_auth_token';
  static const _refreshTokenKey = 'givepoint_refresh_token';
  final FlutterSecureStorage _storage;
  String? _fallbackToken;
  String? _fallbackRefreshToken;

  @override
  Future<String?> readToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } catch (_) {
      return _fallbackToken;
    }
  }

  @override
  Future<void> writeToken(String token) async {
    _fallbackToken = token;
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {
      // Fallback kept in memory when platform secure storage is unavailable.
    }
  }

  @override
  Future<void> deleteToken() async {
    _fallbackToken = null;
    _fallbackRefreshToken = null;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _refreshTokenKey);
    } catch (_) {
      // Ignore secure storage cleanup failure when using fallback.
    }
  }

  @override
  Future<String?> readRefreshToken() async {
    try {
      return await _storage.read(key: _refreshTokenKey);
    } catch (_) {
      return _fallbackRefreshToken;
    }
  }

  @override
  Future<void> writeRefreshToken(String token) async {
    _fallbackRefreshToken = token;
    try {
      await _storage.write(key: _refreshTokenKey, value: token);
    } catch (_) {
      // Fallback kept in memory when platform secure storage is unavailable.
    }
  }

  @override
  Future<void> deleteRefreshToken() async {
    _fallbackRefreshToken = null;
    try {
      await _storage.delete(key: _refreshTokenKey);
    } catch (_) {
      // Ignore secure storage cleanup failure when using fallback.
    }
  }
}

class InMemoryTokenStorage implements TokenStorage {
  String? _token;
  String? _refreshToken;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async {
    _token = token;
  }

  @override
  Future<void> deleteToken() async {
    _token = null;
    _refreshToken = null;
  }

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> writeRefreshToken(String token) async {
    _refreshToken = token;
  }

  @override
  Future<void> deleteRefreshToken() async {
    _refreshToken = null;
  }
}
