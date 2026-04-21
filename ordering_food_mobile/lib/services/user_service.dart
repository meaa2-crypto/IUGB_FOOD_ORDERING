import '../api/api_client.dart';

class UserService {
  UserService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<List<Map<String, dynamic>>> listUsers() async {
    final res = await _api.dio.get('/api/users');
    final data = res.data as Map<String, dynamic>;
    final users = data['users'];
    if (users is List) {
      return users
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> getUserByEmail(String email) async {
    final res = await _api.dio.get(
      '/api/users/by-email',
      queryParameters: {'email': email},
    );
    final data = res.data as Map<String, dynamic>;
    return Map<String, dynamic>.from(data['user'] as Map);
  }
}
