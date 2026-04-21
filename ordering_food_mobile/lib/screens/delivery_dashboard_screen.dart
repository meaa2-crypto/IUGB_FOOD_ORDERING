import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/delivery_service.dart';
import '../services/socket_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/status_chip.dart';

class DeliveryDashboardScreen extends StatefulWidget {
  const DeliveryDashboardScreen({super.key});

  @override
  State<DeliveryDashboardScreen> createState() => _DeliveryDashboardScreenState();
}

class _DeliveryDashboardScreenState extends State<DeliveryDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  StreamSubscription? _socketSub;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _wireRealtime();
  }

  void _wireRealtime() {
    final socket = context.read<SocketService>();
    _socketSub = socket.events.listen((evt) {
      if (evt['type'] == 'delivery.updated' || evt['type'] == 'order.updated') {
        _refresh();
      }
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() {
    return context.read<DeliveryService>().listMyDeliveries();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final initials = (user?.name ?? '??')
        .split(' ')
        .map((e) => e.isNotEmpty ? e[0] : '')
        .take(2)
        .join()
        .toUpperCase();

    return Scaffold(
      backgroundColor: AppTokens.grey50,
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          final deliveries = snapshot.data ?? [];
          final pendingCount = deliveries.where((d) => d['status'] != 'delivered').length;

          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: CustomScrollView(
              slivers: [
                // .delivery-banner
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 60, 20, 40),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppTokens.primary, AppTokens.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(30),
                        bottomRight: Radius.circular(30),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppTokens.accent,
                              radius: 24,
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  color: AppTokens.primaryDark,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user?.name ?? 'Courier',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Courier · ${user?.role ?? 'Zone'}',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.7),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '$pendingCount',
                                    style: const TextStyle(
                                      color: AppTokens.accent,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const Text(
                                    'To deliver',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'COURIER DASHBOARD',
                              style: TextStyle(
                                color: AppTokens.accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                                letterSpacing: 1.2,
                              ),
                            ),
                            IconButton(
                              onPressed: () => auth.logout(),
                              icon: const Icon(Icons.logout, color: Colors.white, size: 20),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Text(
                      'ASSIGNED DELIVERIES',
                      style: TextStyle(
                        color: AppTokens.grey600,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),

                if (snapshot.connectionState == ConnectionState.waiting)
                  const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snapshot.hasError)
                  SliverFillRemaining(
                    child: Center(child: Text('Error: ${snapshot.error}')),
                  )
                else if (deliveries.isEmpty)
                  const SliverFillRemaining(
                    child: Center(child: Text('No deliveries at the moment')),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 80),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final delivery = deliveries[index];
                          final order = delivery['Order'] as Map<String, dynamic>? ?? {};
                          final orderId = order['id']?.toString() ?? '-';
                          final status = delivery['status']?.toString() ?? 'pending';
                          final isDelivered = status == 'delivered';
                          
                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '#$orderId',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                        color: AppTokens.primaryDark,
                                      ),
                                    ),
                                    StatusChip(status: status, compact: true),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  order['delivery_address'] ?? 'No address specified',
                                  style: const TextStyle(
                                    color: AppTokens.grey600,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${order['total_price'] ?? '-'} FCFA · ${order['payment_method'] ?? 'N/A'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppTokens.primary,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (!isDelivered) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                    decoration: BoxDecoration(
                                      color: AppTokens.grey100,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.map_outlined, size: 16, color: AppTokens.primary),
                                        const SizedBox(width: 8),
                                        Text(
                                          'View route',
                                          style: TextStyle(
                                            color: AppTokens.primaryDark,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTokens.success,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(15),
                                        ),
                                      ),
                                      onPressed: () async {
                                        final messenger = ScaffoldMessenger.of(context);
                                        try {
                                          await context.read<DeliveryService>().updateDeliveryStatus(
                                            deliveryId: delivery['id'],
                                            status: 'delivered',
                                          );
                                          _refresh();
                                        } catch (e) {
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(content: Text('Error: $e')),
                                          );
                                        }
                                      },
                                      child: const Text(
                                        '✓ Confirm Delivery',
                                        style: TextStyle(fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                        childCount: deliveries.length,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
