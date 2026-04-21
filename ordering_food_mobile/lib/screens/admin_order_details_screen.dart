import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/menu_service.dart';
import '../services/order_service.dart';
import '../services/user_service.dart';

const _navy2  = Color(0xFF001A45);
const _navy   = Color(0xFF002B6B);
const _muted  = Color(0xFF6B7A99);
const _white  = Colors.white;
const _border = Color(0xFFE2E9F5);
const _text   = Color(0xFF0D1B3E);
const _gold   = Color(0xFFF5C518);
const _bg     = Color(0xFFF4F7FC);
const _red    = Color(0xFF8B1A1A);

class AdminOrderDetailsScreen extends StatefulWidget {
  const AdminOrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<AdminOrderDetailsScreen> createState() => _AdminOrderDetailsScreenState();
}

class _AdminOrderDetailsScreenState extends State<AdminOrderDetailsScreen> {
  late Future<Map<String, dynamic>> _future;

  String? _zoneId;
  String? _deliveryUserId;
  bool _prefilledAssignment = false;
  String? _newStatus;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final orderService = context.read<OrderService>();
    final menuService = context.read<MenuService>();
    final userService = context.read<UserService>();

    final results = await Future.wait([
      orderService.getOrderDetails(widget.orderId),
      menuService.fetchDeliveryZones(),
      userService.listUsers(),
    ]);

    final details = results[0] as Map<String, dynamic>;
    final zones = results[1] as List;
    final users = results[2] as List<Map<String, dynamic>>;

    return {
      'details': details,
      'zones': zones,
      'deliveryUsers': users.where((u) => u['role'] == 'delivery').toList(),
    };
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  void _showSnack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, color: _white)),
      backgroundColor: error ? _red : _navy,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.all(16),
    ));
  }

  Future<void> _assignDelivery() async {
    if (_zoneId == null || _deliveryUserId == null) {
      _showSnack('Choose a zone and a courier', error: true);
      return;
    }
    try {
      await context.read<OrderService>().assignDelivery(
        orderId: widget.orderId,
        deliveryZoneId: _zoneId!,
        assignedTo: _deliveryUserId!,
      );
      _showSnack('Delivery assigned successfully');
    } catch (_) {
      _showSnack('Assignment failed', error: true);
      return;
    }
    await _refresh();
  }

  Future<void> _patchStatus() async {
    if (_newStatus == null || _newStatus!.isEmpty) return;
    try {
      await context.read<OrderService>().patchOrderStatus(
        orderId: widget.orderId,
        status: _newStatus!,
      );
      _showSnack('Status updated');
    } catch (_) {
      _showSnack('Error updating status', error: true);
    }
    await _refresh();
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'created': return 'Created';
      case 'pending': return 'Pending';
      case 'in_progress': return 'In Progress';
      case 'pending_payment': return 'Pending Payment';
      case 'confirmed': return 'Confirmed';
      case 'preparing': return 'Preparing';
      case 'ready': return 'Ready';
      case 'out_for_delivery': return 'Out for Delivery';
      case 'delivered': return 'Delivered';
      case 'picked_up': return 'Picked Up';
      case 'cancelled': return 'Cancelled';
      case 'rejected': return 'Rejected';
      default: return status;
    }
  }

  int _statusStepIndex(String status) {
    const s = ['created', 'pending_payment', 'confirmed', 'preparing', 'ready', 'picked_up'];
    if (status == 'delivered' || status == 'picked_up') return 5;
    if (status == 'out_for_delivery') return 4;
    final idx = s.indexOf(status);
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text('Order Detail #${widget.orderId}', style: const TextStyle(fontWeight: FontWeight.w800, color: _navy2, fontSize: 16)),
        backgroundColor: _white,
        elevation: 0,
        iconTheme: const IconThemeData(color: _navy2),
        centerTitle: true,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _navy));
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline_rounded, size: 42, color: _muted),
                  const SizedBox(height: 12),
                  const Text('Error loading', style: TextStyle(color: _muted)),
                  TextButton(onPressed: _refresh, child: const Text('Retry', style: TextStyle(color: _navy))),
                ],
              ),
            );
          }

          final data = snapshot.data!;
          final details = data['details'] as Map<String, dynamic>;
          final order = details['order'] as Map<String, dynamic>;
          final items = (order['OrderItems'] ?? order['orderItems'] ?? order['order_items'] ?? []) as List;
          final paymentMode = (order['paymentMethod'] ?? order['payment_method'] ?? 'Wallet').toString();
          final status = order['status']?.toString() ?? 'created';
          final isPaid = status.toLowerCase() != 'pending' && status.toLowerCase() != 'created';

          final dtId = order['deliveryTypeID']?.toString() ?? '';
          
          final delivery = order['Delivery'] ?? order['delivery'];
          final review = order['Review'] ?? order['review'];
          
          final zones = data['zones'] as List;
          final deliveryUsers = data['deliveryUsers'] as List;

          final total = order['totalPrice'] != null ? double.tryParse(order['totalPrice'].toString()) : (order['total_price'] != null ? double.tryParse(order['total_price'].toString()) : null);
          
          final isDeliveryOrder = dtId.isNotEmpty && 
              !dtId.toLowerCase().contains('pickup') && 
              !dtId.toLowerCase().contains('onsite') && 
              !dtId.toLowerCase().contains('on_site');
          final isOnSite = !isDeliveryOrder; 
          
          final userMap = order['User'] is Map ? order['User'] as Map : (order['user'] is Map ? order['user'] as Map : {});
          final studentName = userMap['name']?.toString() ?? 'Unknown';
          
          final created = DateTime.tryParse(order['createdAt']?.toString() ?? '')?.toLocal();
          final dateStr = created != null
              ? '${created.day.toString().padLeft(2,'0')}/${created.month.toString().padLeft(2,'0')}/${created.year} at ${created.hour.toString().padLeft(2,'0')}:${created.minute.toString().padLeft(2,'0')}'
              : '-';

          String? currentZoneId;
          String? currentAssignedTo;
          if (delivery is Map) {
            currentZoneId = delivery['deliveryTypeID']?.toString() ?? delivery['delivery_type_id']?.toString() ?? delivery['delivery_zone_id']?.toString();
            currentAssignedTo = delivery['assignedTo']?.toString() ?? delivery['assigned_to']?.toString();
          }

          if (!_prefilledAssignment && isDeliveryOrder) {
            if (_zoneId == null) {
              if (currentZoneId != null && currentZoneId.isNotEmpty) {
                _zoneId = currentZoneId;
              } else if (dtId.isNotEmpty) {
                _zoneId = dtId;
              }
            }
            if (_deliveryUserId == null && currentAssignedTo != null) _deliveryUserId = currentAssignedTo;
            _prefilledAssignment = true;
          }

          String itemsStr = items.isEmpty ? '—' : items.map((it) {
            final qty = it['quantity']?.toString() ?? '1';
            final mi = it['MenuItem'] ?? it['menuItem'] ?? it['menu_items'] ?? it['MenuItems'] ?? it['menu_item'] ?? {};
            final name = mi['name']?.toString() ?? 'Unknown';
            return '$name ×$qty';
          }).join('\n');

          return RefreshIndicator(
            onRefresh: _refresh,
            color: _navy,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              children: [
                /* --- HERO STATUS BLOCK --- */
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  decoration: BoxDecoration(
                    color: _navy2,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: _navy2.withValues(alpha: 0.15), blurRadius: 20, offset: const Offset(0, 8))],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('CURRENT STATUS', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11, letterSpacing: 1.0, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text(
                            _statusLabel(status),
                            style: const TextStyle(color: _gold, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle),
                        child: const Icon(Icons.receipt_long_rounded, color: _gold, size: 28),
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                /* --- WIDE/NARROW LAYOUT ENGINE --- */
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 850;
                    
                    final infoCard = _buildCard(
                      icon: Icons.info_outline_rounded,
                      title: 'Order Information',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoRow('ID', '#${widget.orderId}', isId: true),
                          _infoRow('Student', studentName, boldValue: true),
                          _infoRow('Date', dateStr),
                          _infoRow('Total', total != null ? '${total.toStringAsFixed(0)} FCFA' : '— FCFA', highlight: true),
                          _infoRow('Payment', isPaid ? 'Paid via $paymentMode' : 'Pending', customColor: const Color(0xFF10B981)),
                          _infoRow('Item(s)', itemsStr),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(10)),
                            child: Row(
                              children: [
                                const Icon(Icons.star_rounded, color: _gold, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    review != null ? '${review['rating']}/5 — ${review['comment'] ?? ''}' : 'No student review yet.',
                                    style: TextStyle(color: review != null ? _text : _muted, fontSize: 12, fontStyle: review == null ? FontStyle.italic : FontStyle.normal),
                                  ),
                                )
                              ],
                            ),
                          )
                        ],
                      ),
                    );

                    final deliveryCard = _buildCard(
                      icon: isDeliveryOrder ? Icons.two_wheeler_rounded : Icons.storefront_rounded,
                      title: 'Delivery Mode',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDeliveryOrder ? const Color(0xFFEBF8FF) : const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: isDeliveryOrder ? const Color(0xFFBAE6FD) : const Color(0xFFBBF7D0)),
                            ),
                            child: Row(
                              children: [
                                Icon(isDeliveryOrder ? Icons.local_shipping_rounded : Icons.check_circle_rounded, color: isDeliveryOrder ? const Color(0xFF0284C7) : const Color(0xFF16A34A)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    isDeliveryOrder ? 'Campus Delivery' : 'On-site Pickup',
                                    style: TextStyle(fontWeight: FontWeight.w700, color: isDeliveryOrder ? const Color(0xFF0369A1) : const Color(0xFF15803D), fontSize: 14),
                                  ),
                                )
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (!isDeliveryOrder)
                            const Text('This order will be picked up by the student at the counter. No delivery action needed.', style: TextStyle(color: _muted, height: 1.5, fontSize: 13))
                          else ...[
                            _buildDropdown(
                              label: 'Delivery Zone',
                              value: _zoneId,
                              items: zones.map((z) => DropdownMenuItem<String>(value: (z as dynamic).id?.toString() ?? '', child: Text((z as dynamic).name as String))).toList(),
                              onChanged: (v) => setState(() => _zoneId = v),
                            ),
                            const SizedBox(height: 16),
                            _buildDropdown(
                              label: 'Assigned Courier',
                              value: _deliveryUserId,
                              items: deliveryUsers.map((u) => DropdownMenuItem<String>(value: u['id']?.toString() ?? '', child: Text(u['name']?.toString() ?? u['email']?.toString() ?? 'Courier'))).toList(),
                              onChanged: (v) => setState(() => _deliveryUserId = v),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _assignDelivery,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _navy, foregroundColor: _white, elevation: 0,
                                  shadowColor: Colors.transparent,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: Text(currentAssignedTo == null ? 'Assign Courier' : 'Update Assignment', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, letterSpacing: 0.5)),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );

                    final statusCard = _buildCard(
                      icon: Icons.tune_rounded,
                      title: 'Tracking & Status',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          /* Timeline */
                          _buildTimeline(_statusStepIndex(status), isDeliveryOrder),
                          const Divider(color: _border, height: 32),
                          const Text('UPDATE STATUS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5)),
                          const SizedBox(height: 12),
                          _buildDropdown(
                            label: 'New Status',
                            value: _newStatus ?? (isOnSite && status != 'cancelled' && status != 'rejected' ? 'picked_up' : status),
                            items: const [
                              DropdownMenuItem(value: 'pending', child: Text('pending')),
                              DropdownMenuItem(value: 'created', child: Text('created')),
                              DropdownMenuItem(value: 'in_progress', child: Text('in_progress')),
                              DropdownMenuItem(value: 'pending_payment', child: Text('pending_payment')),
                              DropdownMenuItem(value: 'confirmed', child: Text('confirmed')),
                              DropdownMenuItem(value: 'preparing', child: Text('preparing')),
                              DropdownMenuItem(value: 'ready', child: Text('ready')),
                              DropdownMenuItem(value: 'out_for_delivery', child: Text('out_for_delivery')),
                              DropdownMenuItem(value: 'delivered', child: Text('delivered')),
                              DropdownMenuItem(value: 'picked_up', child: Text('picked_up')),
                              DropdownMenuItem(value: 'cancelled', child: Text('cancelled')),
                              DropdownMenuItem(value: 'rejected', child: Text('rejected')),
                            ],
                            onChanged: (v) => setState(() => _newStatus = v),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _newStatus != null ? _patchStatus : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _gold, foregroundColor: _navy2, elevation: 0,
                                shadowColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Update', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                            ),
                          ),
                        ],
                      ),
                    );

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: infoCard),
                          const SizedBox(width: 20),
                          Expanded(child: deliveryCard),
                          const SizedBox(width: 20),
                          Expanded(child: statusCard),
                        ]
                      );
                    } else {
                      return Column(
                        children: [
                          infoCard,
                          const SizedBox(height: 20),
                          deliveryCard,
                          const SizedBox(height: 20),
                          statusCard,
                        ]
                      );
                    }
                  }
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCard({required IconData icon, required String title, required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _navy.withValues(alpha: 0.03), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: _navy, size: 20),
              ),
              const SizedBox(width: 14),
              Text(title.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: _navy2)),
            ],
          ),
          const SizedBox(height: 24),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool isId = false, bool highlight = false, Color? customColor, bool boldValue = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: const TextStyle(fontSize: 13, color: _muted, fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: highlight ? 15 : 13,
                fontFamily: isId ? 'monospace' : null,
                letterSpacing: isId ? 0.5 : 0,
                color: customColor ?? (highlight || isId ? _navy2 : _text),
                fontWeight: highlight || isId || boldValue ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildDropdown({required String label, required String? value, required List<DropdownMenuItem<String>> items, required void Function(String?)? onChanged}) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      icon: const Icon(Icons.expand_more_rounded, color: _muted, size: 22),
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _navy2, fontFamily: 'inherit'),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w500),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        filled: true,
        fillColor: _white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border, width: 1.5)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border, width: 1.5)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _navy, width: 2.0)),
      ),
    );
  }

  Widget _buildTimeline(int currentStep, bool isDelivery) {
    final steps = [
      {'label': 'Created'},
      {'label': 'Payment'},
      {'label': 'Confirmed'},
      {'label': 'Preparing'},
      {'label': 'Ready'},
      {'label': isDelivery ? 'Delivered' : 'Picked Up'},
    ];

    return Column(
      children: List.generate(steps.length, (i) {
        final isDone = i < currentStep;
        final isActive = i == currentStep;
        final isLast = i == steps.length - 1;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  Container(
                    width: 16, height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: isDone || isActive ? (isActive ? _gold : _navy) : _border, width: 3),
                      color: isDone ? _navy : _white,
                    ),
                  ),
                  if (!isLast)
                    Expanded(child: Container(width: 2, color: isDone ? _navy : _border)),
                ],
              ),
              const SizedBox(width: 16),
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Text(
                      steps[i]['label']!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isActive || isDone ? FontWeight.w800 : FontWeight.w500,
                        color: isActive || isDone ? _navy2 : _muted,
                      ),
                    ),
                    if (isActive)
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Text('Current status', style: TextStyle(fontSize: 11, color: _gold, fontWeight: FontWeight.w700)),
                      )
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
