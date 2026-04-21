import '../api/api_client.dart';

class SettingsService {
  SettingsService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<int> getLowStockThreshold() async {
    final res = await _api.dio.get('/api/settings/low-stock-threshold');
    final data = res.data as Map<String, dynamic>;
    return (data['threshold'] as num).toInt();
  }

  Future<void> updateLowStockThreshold(int threshold) async {
    await _api.dio.put(
      '/api/settings/low-stock-threshold',
      data: {'threshold': threshold},
    );
  }
}
