import 'package:web/web.dart' as web;

class TokenStorage {
  static const String _accessTokenKey = 'jwt_access_token';
  static const String _refreshTokenKey = 'jwt_refresh_token';

  Future<void> saveAccessToken(String token) async {
    web.window.localStorage.setItem(_accessTokenKey, token);
  }

  Future<void> saveRefreshToken(String token) async {
    web.window.localStorage.setItem(_refreshTokenKey, token);
  }

  Future<String?> getAccessToken() async {
    final v = web.window.localStorage.getItem(_accessTokenKey);
    if (v == null || v.isEmpty) return null;
    return v;
  }

  Future<String?> getRefreshToken() async {
    final v = web.window.localStorage.getItem(_refreshTokenKey);
    if (v == null || v.isEmpty) return null;
    return v;
  }

  Future<void> clearTokens() async {
    web.window.localStorage.removeItem(_accessTokenKey);
    web.window.localStorage.removeItem(_refreshTokenKey);
  }
}
