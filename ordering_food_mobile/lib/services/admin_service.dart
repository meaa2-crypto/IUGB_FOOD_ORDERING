import '../api/api_client.dart';

class AdminService {
  AdminService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<Map<String, dynamic>> getStats({int days = 7}) async {
    final res = await _api.dio.get(
      '/api/admin/stats',
      queryParameters: {'days': days},
    );
    return (res.data as Map<String, dynamic>);
  }
}
