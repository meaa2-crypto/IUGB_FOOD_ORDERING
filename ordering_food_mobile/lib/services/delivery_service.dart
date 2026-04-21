import '../api/api_client.dart';

class DeliveryService {
  DeliveryService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<List<Map<String, dynamic>>> listMyDeliveries() async {
    final res = await _api.dio.get('/api/deliveries');
    final data = res.data as Map<String, dynamic>;
    final deliveries = data['deliveries'];
    if (deliveries is List) {
      return deliveries
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  Future<void> updateDeliveryStatus({
    required int deliveryId,
    required String status,
  }) async {
    await _api.dio.patch(
      '/api/deliveries/$deliveryId/status',
      data: {'status': status},
    );
  }
}
