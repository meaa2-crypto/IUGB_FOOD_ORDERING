import 'dart:async';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../services/offline_checkout_storage.dart';
import '../services/order_service.dart';

class OfflineCheckoutProvider extends ChangeNotifier {
  OfflineCheckoutProvider({
    required OrderService orderService,
    required OfflineCheckoutStorage storage,
  }) : _orderService = orderService,
       _storage = storage;

  final OrderService _orderService;
  final OfflineCheckoutStorage _storage;

  final List<Map<String, dynamic>> _queue = [];

  final Connectivity _connectivity = Connectivity();
  StreamSubscription? _connectivitySub;

  bool _loaded = false;
  bool _processing = false;
  Timer? _timer;

  String? _lastCompletedOrderId;
  String? get lastCompletedOrderId => _lastCompletedOrderId;

  bool get isLoaded => _loaded;
  bool get isProcessing => _processing;

  int get pendingCount =>
      _queue.where((j) => (j['state'] as String?) != 'done').length;

  List<Map<String, dynamic>> get jobs => List.unmodifiable(_queue);

  Future<void> init() async {
    if (_loaded) return;
    final items = await _storage.loadQueue();
    _queue
      ..clear()
      ..addAll(items);

    for (final j in _queue) {
      if (j['state']?.toString() == 'processing') {
        j['state'] = 'queued';
      }
    }
    await _persist();

    _loaded = true;
    notifyListeners();

    _connectivitySub ??= _connectivity.onConnectivityChanged.listen((results) {
      if (results.every((r) => r == ConnectivityResult.none)) return;
      processQueue();
    });

    await processQueue();
    _ensureTimer();
  }

  void _ensureTimer() {
    _timer ??= Timer.periodic(const Duration(seconds: 8), (_) {
      processQueue();
    });
  }

  Future<void> enqueueCheckout({
    required Map<String, dynamic> orderPayload,
    required String paymentMethod,
    String paymentStatus = 'paid',
  }) async {
    final now = DateTime.now();
    final jobId = _newId();

    final job = <String, dynamic>{
      'id': jobId,
      'createdAt': now.toIso8601String(),
      'state': 'queued',
      'attempts': 0,
      'nextAttemptAt': now.toIso8601String(),
      'orderPayload': orderPayload,
      'itemsCount': _itemsCount(orderPayload),
      'total': _estimateTotal(orderPayload),
      'slotLabel': orderPayload['timeSlotLabel'],
      'paymentMethod': paymentMethod,
      'paymentStatus': paymentStatus,
      'orderId': null,
      'paymentId': null,
      'orderKey': 'ord:$jobId',
      'paymentKey': 'pay:$jobId:$paymentMethod:$paymentStatus',
      'lastError': null,
    };

    _queue.insert(0, job);
    await _persist();
    notifyListeners();

    await processQueue();
  }

  Future<void> retryNow(String jobId) async {
    final j = _queue.cast<Map<String, dynamic>>().firstWhere(
      (x) => x['id'] == jobId,
      orElse: () => <String, dynamic>{},
    );
    if (j.isEmpty) return;

    j['nextAttemptAt'] = DateTime.now().toIso8601String();
    if (j['state'] != 'done') j['state'] = 'queued';
    await _persist();
    notifyListeners();

    await processQueue();
  }

  Future<void> cancelJob(String jobId) async {
    _queue.removeWhere((j) => j['id'] == jobId);
    await _persist();
    notifyListeners();
  }

  void consumeLastCompletedOrderId() {
    _lastCompletedOrderId = null;
  }

  Future<void> processQueue() async {
    if (!_loaded) return;
    if (_processing) return;

    final next = _findNextRunnable();
    if (next == null) return;

    _processing = true;
    notifyListeners();

    try {
      await _runJob(next);
    } finally {
      _processing = false;
      notifyListeners();
    }
  }

  Map<String, dynamic>? _findNextRunnable() {
    final now = DateTime.now();
    for (final j in _queue) {
      final state = j['state']?.toString() ?? 'queued';
      if (state == 'done') continue;

      final nextAttemptAtRaw = j['nextAttemptAt']?.toString();
      final nextAttemptAt = nextAttemptAtRaw == null
          ? now
          : DateTime.tryParse(nextAttemptAtRaw);
      if (nextAttemptAt == null) return j;
      if (!nextAttemptAt.isAfter(now)) return j;
    }
    return null;
  }

  Future<void> _runJob(Map<String, dynamic> job) async {
    final attempts = job['attempts'] != null ? int.tryParse(job['attempts'].toString()) ?? 0 : 0;
    job['attempts'] = attempts + 1;
    job['state'] = 'processing';
    job['lastError'] = null;
    await _persist();
    notifyListeners();

    try {
      String orderId;
      final existingOrderId = job['orderId']?.toString();
      if (existingOrderId != null && existingOrderId.isNotEmpty) {
        orderId = existingOrderId;
      } else {
        final payload = Map<String, dynamic>.from(job['orderPayload'] as Map);
        orderId = await _orderService.createOrder(
          timeSlotId: payload['timeSlotId'] != null ? (payload['timeSlotId'] as num).toInt() : null,
          deliveryType: payload['deliveryType'] as String,
          deliveryZoneId: payload['deliveryZoneId']?.toString(),
          items: (payload['items'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
          idempotencyKey: job['orderKey'] as String,
        );
        job['orderId'] = orderId;
        await _persist();
      }

      final existingPaymentId = job['paymentId']?.toString();
      if (existingPaymentId == null || existingPaymentId.isEmpty) {
        final paymentId = await _orderService.createPayment(
          orderId: orderId,
          method: job['paymentMethod'] as String,
          status: job['paymentStatus'] as String,
          idempotencyKey: job['paymentKey'] as String,
        );
        job['paymentId'] = paymentId;
        await _persist();
      }

      if (job['paymentMethod'] == 'mobile_money' &&
          job['paymentStatus'] == 'unpaid') {
        await _orderService.confirmMobileMoneyPaymentSimulated(
          orderId: orderId,
        );
      }

      job['state'] = 'done';
      job['nextAttemptAt'] = DateTime.now().toIso8601String();
      await _persist();

      _lastCompletedOrderId = job['orderId']?.toString();
      notifyListeners();
    } catch (e) {
      job['state'] = 'queued';
      job['lastError'] = e.toString();
      final nextDelay = _computeBackoffSeconds(
        (job['attempts'] as num).toInt(),
      );
      job['nextAttemptAt'] = DateTime.now()
          .add(Duration(seconds: nextDelay))
          .toIso8601String();
      await _persist();
      notifyListeners();
    }
  }

  int _computeBackoffSeconds(int attempts) {
    final base = min(60, 2 << min(5, attempts));
    final jitter = Random().nextInt(3);
    return max(3, base + jitter);
  }

  Future<void> _persist() async {
    await _storage.saveQueue(_queue);
  }

  String _newId() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    final r = Random().nextInt(1 << 32);
    return '${ms}_$r';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _connectivitySub?.cancel();
    super.dispose();
  }

  int _itemsCount(Map<String, dynamic> payload) {
    final items = payload['items'];
    if (items is! List) return 0;
    var total = 0;
    for (final it in items) {
      if (it is Map && it['quantity'] is num) {
        total += (it['quantity'] as num).toInt();
      }
    }
    return total;
  }

  double? _estimateTotal(Map<String, dynamic> payload) {
    final items = payload['items'];
    if (items is! List) return null;

    double total = 0;
    var ok = true;
    for (final it in items) {
      if (it is! Map) {
        ok = false;
        continue;
      }
      final qty = it['quantity'] != null ? int.tryParse(it['quantity'].toString()) : null;
      final unit = it['unitPrice'] != null ? double.tryParse(it['unitPrice'].toString()) : null;
      if (qty == null || unit == null) {
        ok = false;
        continue;
      }
      total += qty * unit;
    }
    return ok ? total : null;
  }
}
