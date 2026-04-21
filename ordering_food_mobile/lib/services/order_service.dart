import '../api/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'dart:math';

class OrderService {
  OrderService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<String> createOrder({
    int? timeSlotId,
    required String deliveryType,
    String? deliveryZoneId,
    required List<Map<String, dynamic>> items,
    String? idempotencyKey,
  }) async {
    final payload = <String, dynamic>{
      'deliveryType': deliveryType,
      'items': items,
    };
    if (timeSlotId != null) {
      payload['timeSlotId'] = timeSlotId;
    }
    if (deliveryZoneId != null) {
      payload['deliveryZoneId'] = deliveryZoneId;
    }

    payload.removeWhere((_, v) => v == null);
    if (kDebugMode) {
      debugPrint('createOrder payload: $payload');
    }

    final res = await _api.dio.post(
      '/api/orders',
      data: payload,
      options: idempotencyKey == null
          ? null
          : Options(headers: {'Idempotency-Key': idempotencyKey}),
    );

    final data = res.data as Map<String, dynamic>;
    return data['orderId']?.toString() ?? '';
  }

  Future<String> createPayment({
    required String orderId,
    required String method,
    required String status,
    String? idempotencyKey,
  }) async {
    final key =
        idempotencyKey ??
        (() {
          final rand = Random().nextInt(1 << 32);
          return 'pay:$orderId:$method:$status:${DateTime.now().millisecondsSinceEpoch}:$rand';
        })();
    final res = await _api.dio.post(
      '/api/orders/$orderId/payments',
      data: {'method': method, 'status': status},
      options: Options(headers: {'Idempotency-Key': key}),
    );

    final data = res.data as Map<String, dynamic>;
    return data['paymentId']?.toString() ?? '';
  }

  Future<void> confirmMobileMoneyPaymentSimulated({required String orderId}) async {
    await _api.dio.post('/api/orders/$orderId/payments/confirm-simulated');
  }

  Future<Map<String, dynamic>> getOrderDetails(String orderId) async {
    final res = await _api.dio.get('/api/orders/$orderId');
    return (res.data as Map<String, dynamic>);
  }

  Future<List<Map<String, dynamic>>> listMyOrders() async {
    final res = await _api.dio.get('/api/orders/my');
    final data = res.data as Map<String, dynamic>;
    final orders = data['orders'];
    if (orders is List) {
      return orders
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> listOrders({String? status}) async {
    final res = await _api.dio.get(
      '/api/orders',
      queryParameters: status == null ? null : {'status': status},
    );
    final data = res.data as Map<String, dynamic>;
    final orders = data['orders'];
    if (orders is List) {
      return orders
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  Future<void> patchOrderStatus({
    required String orderId,
    required String status,
  }) async {
    await _api.dio.patch(
      '/api/orders/$orderId/status',
      data: {'status': status},
    );
  }

  Future<String> assignDelivery({
    required String orderId,
    required String deliveryZoneId,
    required String assignedTo,
  }) async {
    final res = await _api.dio.post(
      '/api/orders/$orderId/delivery/assign',
      data: {'deliveryZoneId': deliveryZoneId, 'assignedTo': assignedTo},
    );
    final data = res.data as Map<String, dynamic>;
    return data['deliveryId']?.toString() ?? '';
  }
}
