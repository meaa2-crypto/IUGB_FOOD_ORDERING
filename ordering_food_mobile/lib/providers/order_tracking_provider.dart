import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/order_service.dart';
import '../services/socket_service.dart';

class OrderTrackingProvider extends ChangeNotifier {
  OrderTrackingProvider({
    required OrderService orderService,
    required SocketService socketService,
  }) : _orderService = orderService,
       _socketService = socketService;

  final OrderService _orderService;
  final SocketService _socketService;

  String? orderId;
  String? orderStatus;
  String? paymentStatus;
  String? deliveryStatus;
  String? deliveryTypeId;
  double? totalPrice;

  bool isLoading = false;
  String? error;

  final List<String> events = [];
  StreamSubscription? _sub;

  Future<void> start(String id) async {
    orderId = id;
    events.clear();
    error = null;

    isLoading = true;
    notifyListeners();

    await _refreshDetails();
    await _socketService.connect();
    _socketService.joinOrder(id);

    _sub?.cancel();
    _sub = _socketService.events.listen((evt) {
      final type = evt['type'] as String?;
      if (type == null) return;

      if (type == 'order.updated') {
        final data = evt['data'];
        if (data is Map && data['status'] != null) {
          orderStatus = data['status'].toString();
        }
      }

      if (type == 'payment.updated') {
        final data = evt['data'];
        if (data is Map && data['status'] != null) {
          paymentStatus = data['status'].toString();
        }
      }

      if (type == 'delivery.updated') {
        final data = evt['data'];
        if (data is Map && data['status'] != null) {
          deliveryStatus = data['status'].toString();
        }
      }

      if (type == 'connect_error') {
        error = 'Socket error';
      }

      events.add(type);
      notifyListeners();
    });

    isLoading = false;
    notifyListeners();
  }

  Future<void> _refreshDetails() async {
    if (orderId == null) return;

    try {
      final details = await _orderService.getOrderDetails(orderId!);
      final order = details['order'] as Map<String, dynamic>;
      orderStatus = order['status']?.toString();
      deliveryTypeId = order['deliveryTypeID']?.toString();
      totalPrice = double.tryParse(order['totalPrice']?.toString() ?? '');

      final payment = details['payment'];
      if (payment is Map) {
        paymentStatus = payment['status']?.toString();
      }

      final delivery = details['delivery'];
      if (delivery is Map) {
        deliveryStatus = delivery['status']?.toString();
      }
    } catch (e) {
      error = 'Failed to load order';
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    final id = orderId;
    if (id != null) {
      _socketService.leaveOrder(id);
    }
    super.dispose();
  }
}
