import '../api/api_client.dart';
import '../models/user.dart';

class AuthService {
  AuthService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<(AppUser user, String accessToken, String refreshToken)> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.dio.post(
      '/api/auth/login',
      data: {'email': email, 'password': password},
    );

    final data = res.data as Map<String, dynamic>;
    final user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    final accessToken = data['token'] as String;
    final refreshToken = data['refreshToken'] as String;
    return (user, accessToken, refreshToken);
  }

  Future<(String accessToken, String refreshToken)> refresh({
    required String refreshToken,
  }) async {
    final res = await _api.dio.post(
      '/api/auth/refresh',
      data: {'refreshToken': refreshToken},
    );

    final data = res.data as Map<String, dynamic>;
    return (data['token'] as String, data['refreshToken'] as String);
  }

  Future<void> logout({required String refreshToken}) async {
    await _api.dio.post(
      '/api/auth/logout',
      data: {'refreshToken': refreshToken},
    );
  }

  Future<AppUser> me() async {
    final res = await _api.dio.get('/api/auth/me');
    final data = res.data as Map<String, dynamic>;
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }
}
