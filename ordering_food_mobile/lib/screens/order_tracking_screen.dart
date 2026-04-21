import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/order_tracking_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/status_chip.dart';
import 'rate_order_screen.dart';
import 'qr_pay_display_screen.dart';

class OrderTrackingScreen extends StatelessWidget {
  const OrderTrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tracking = context.watch<OrderTrackingProvider>();

    final orderStatus = tracking.orderStatus?.toLowerCase() ?? 'pending';
    final deliveryStatus = tracking.deliveryStatus?.toLowerCase() ?? 'pending';
    final canRate = tracking.orderId != null &&
        (orderStatus == 'delivered' || deliveryStatus == 'delivered');

    final needsQrCode = tracking.orderId != null &&
        (orderStatus == 'pending' || orderStatus == 'picked_up') &&
        tracking.deliveryTypeId == 'DT-ONSITE';

    // Derive status label
    String statusLabel = 'Pending';
    if (orderStatus == 'processing') statusLabel = 'Preparing';
    if (orderStatus == 'ready') statusLabel = 'Ready';
    if (deliveryStatus == 'in_transit') statusLabel = 'On the way';
    if (orderStatus == 'delivered' || deliveryStatus == 'delivered') statusLabel = 'Delivered';

    return Scaffold(
      backgroundColor: AppTokens.grey50,
      body: CustomScrollView(
        slivers: [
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
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Order Tracking',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white, fontSize: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Order #${tracking.orderId ?? '-'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    statusLabel,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 8),
                  if (tracking.totalPrice != null)
                     Text(
                        'Amount: ${tracking.totalPrice?.toStringAsFixed(0)} FCFA',
                        style: const TextStyle(color: AppTokens.accent, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (needsQrCode && tracking.totalPrice != null) ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTokens.accent,
                      foregroundColor: AppTokens.primaryDark,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => QrPayDisplayScreen(
                            orderId: tracking.orderId,
                            amount: tracking.totalPrice,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.qr_code, size: 20),
                    label: Text(
                      orderStatus == 'picked_up' ? 'View my verification QR' : 'View my payment QR Code',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                
                // Timeline
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTokens.grey200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Order Steps', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 20),
                      OrderTimeline(currentStatus: tracking.orderStatus ?? 'pending'),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),

                // Details
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTokens.grey200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Details', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Payment Status', style: TextStyle(color: AppTokens.grey600)),
                          Text(tracking.paymentStatus ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Delivery Type', style: TextStyle(color: AppTokens.grey600)),
                          Text(tracking.deliveryTypeId ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Courier / Status', style: TextStyle(color: AppTokens.grey600)),
                          Text(tracking.deliveryStatus ?? '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                
                if (canRate) ...[
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTokens.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RateOrderScreen(orderId: tracking.orderId!),
                        ),
                      );
                    },
                    child: const Text('Rate this order', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 24),
                ],

                if (tracking.error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Text('Error: ${tracking.error}', style: const TextStyle(color: AppTokens.error)),
                  ),

                if (tracking.events.isNotEmpty) ...[
                  const Text('Server Logs (Debug)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 8),
                  ...tracking.events.map((e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(e, style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                      )),
                  const SizedBox(height: 60),
                ]
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
