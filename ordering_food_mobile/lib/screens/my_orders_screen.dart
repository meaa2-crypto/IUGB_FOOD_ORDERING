import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/order_tracking_provider.dart';
import '../services/order_service.dart';
import '../widgets/phone_scaffold.dart';
import '../widgets/status_chip.dart';
import 'order_tracking_screen.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() {
    final service = context.read<OrderService>();
    return service.listMyOrders();
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future;
  }

  Future<void> _openTracking(String orderId) async {
    final tracking = context.read<OrderTrackingProvider>();
    await tracking.start(orderId);
    if (!mounted) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OrderTrackingScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return PhoneScaffold(
      title: 'My Orders',
      subtitle: 'HISTORY & STATUS',
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error loading orders'));
          }

          final orders = snapshot.data ?? const [];

          if (orders.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('No orders yet')),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final o = orders[index];
                final id =
                    o['id']?.toString() ?? o['orderID']?.toString();
                final status = o['status']?.toString() ?? '-';
                final totalRaw = o['total_price'] ?? o['totalPrice'];
                final total = totalRaw != null
                    ? double.tryParse(totalRaw.toString())
                    : null;
                final createdAt =
                    (o['created_at'] ?? o['createdAt'])?.toString();

                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    title: Text(
                      'Order #${id ?? '-'}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusChip(status: status, compact: true),
                        if (createdAt != null) const SizedBox(height: 6),
                        if (createdAt != null) Text(createdAt),
                      ],
                    ),
                    trailing: Text(
                      total != null ? '${total.toStringAsFixed(0)} FCFA' : '-',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onTap: id == null ? null : () => _openTracking(id),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
