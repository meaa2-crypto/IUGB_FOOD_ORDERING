import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/menu_item_option.dart';
import '../providers/cart_provider.dart';
import '../providers/menu_provider.dart';
import '../providers/offline_checkout_provider.dart';
import '../providers/order_tracking_provider.dart';
import '../services/menu_service.dart';
import '../services/wallet_service.dart';
import '../theme/app_tokens.dart';
import 'order_tracking_screen.dart';
import 'qr_pay_display_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _submitting = false;
  String _paymentMethod = 'wallet';
  double? _walletBalance;
  bool _walletLoading = false;
  bool _handledCompleted = false;
  double _lastSubmittedTotal = 0;

  String _mmOperator = 'mtn';
  final _mmPhoneCtrl = TextEditingController();

  OfflineCheckoutProvider? _offline;
  VoidCallback? _offlineListener;

  Future<void> _editLineOptions(CartLine line) async {
    final menuSvc = context.read<MenuService>();

    List<MenuItemOption> opts;
    try {
      opts = await menuSvc.fetchMenuItemOptions(line.item.id);
    } catch (_) {
      opts = [];
    }
    if (!mounted) return;
    if (opts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No options available.')),
      );
      return;
    }

    final selected = <int>{...line.optionIds};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            final picked = opts.where((o) => selected.contains(o.id)).toList();
            final unitTotal =
                line.item.price +
                picked.fold(0.0, (sum, o) => sum + o.priceDelta);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Edit: ${line.item.name}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final o in opts)
                            CheckboxListTile(
                              value: selected.contains(o.id),
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    selected.add(o.id);
                                  } else {
                                    selected.remove(o.id);
                                  }
                                });
                              },
                              title: Text(o.name),
                              subtitle: Text(
                                '${o.priceDelta >= 0 ? '+' : ''}${o.priceDelta.toStringAsFixed(0)} FCFA',
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Price: ${unitTotal.toStringAsFixed(0)} FCFA',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        final cart = this.context.read<CartProvider>();
                        cart.updateLineOptions(line, picked);
                      },
                      child: const Text('Update'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _buttonLabel() {
    if (_paymentMethod == 'wallet') return 'Pay with Wallet';
    if (_paymentMethod == 'qr_pay') return 'Pay at Counter (QR)';
    return 'Pay (simulated)';
  }

  String _extractBackendMessage(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        if (data['message'] != null) {
          return data['message'].toString();
        }
        final err = data['error'];
        if (err is Map && err['message'] != null) {
          return err['message'].toString();
        }
        if (err is String && err.isNotEmpty) {
          return err;
        }
      }
      if (data is String && data.isNotEmpty) return data;
      if (e.message != null && e.message!.isNotEmpty) {
        return e.message!;
      }
    }
    return '';
  }

  String _friendlyError(Object e) {
    final msg = _extractBackendMessage(e);
    final m = msg.toLowerCase();

    if (m.contains('insufficient wallet balance')) {
      return 'Insufficient Wallet balance.';
    }
    if (m.contains('insufficient stock')) {
      return 'Insufficient stock for one or more items.';
    }
    if (m.contains('insufficient tickets')) {
      return 'Insufficient tickets.';
    }
    if (m.contains('time slot capacity exceeded')) {
      return 'This time slot is full. Please choose another.';
    }
    if (m.contains('invalid time slot')) {
      return 'Invalid time slot.';
    }
    if (m.contains('deliveryzoneid is required')) {
      return 'Please select a delivery zone.';
    }
    if (m.contains('payment already exists')) {
      return 'This order has already been paid.';
    }
    if (m.contains('idempotency-key conflict')) {
      return 'Payment already attempted. Please wait a few seconds.';
    }
    if (m.contains('already being processed')) {
      return 'Payment is being processed. Please wait a few seconds.';
    }
    if (m.contains('socketexception') || m.contains('failed host lookup')) {
      return 'Cannot reach the server. Check your internet connection.';
    }
    if (m.contains('timeout') || m.contains('connection timeout')) {
      return 'The server is taking too long to respond. Please retry.';
    }

    if (e is DioException) {
      final status = e.response?.statusCode;
      if (status != null) {
        return msg.isEmpty
            ? 'Server error ($status).'
            : 'Server error ($status): $msg';
      }
      if (msg.isNotEmpty) {
        return 'Network error: $msg';
      }
      return 'Network error. Check your connection and try again.';
    }

    return msg.isEmpty ? 'Error placing order' : msg;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_paymentMethod == 'wallet' || _paymentMethod == 'qr_pay') {
        _loadWalletBalance();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final offline = context.read<OfflineCheckoutProvider>();
    if (!identical(_offline, offline)) {
      _offlineListener?.call();
      _offlineListener = null;
      _offline = offline;

      void listener() {
        final completedOrderId = offline.lastCompletedOrderId;
        if (completedOrderId == null) return;
        if (_handledCompleted) return;

        _handledCompleted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          offline.consumeLastCompletedOrderId();
          _handledCompleted = false;
          final tracking = context.read<OrderTrackingProvider>();
          await tracking.start(completedOrderId);
          if (!mounted) return;
          
          if (_paymentMethod == 'qr_pay' || context.read<CartProvider>().deliveryType == 'on_site') {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => QrPayDisplayScreen(
                  orderId: completedOrderId,
                  amount: _lastSubmittedTotal,
                ),
              ),
            );
          } else {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const OrderTrackingScreen()),
            );
          }
        });
      }

      offline.addListener(listener);
      _offlineListener = () => offline.removeListener(listener);
    }
  }

  @override
  void dispose() {
    _offlineListener?.call();
    _offlineListener = null;
    _mmPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWalletBalance() async {
    setState(() {
      _walletLoading = true;
    });

    try {
      final svc = context.read<WalletService>();
      final b = await svc.getMyBalance();
      if (!mounted) return;
      setState(() {
        _walletBalance = b;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _walletBalance = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _walletLoading = false;
        });
      }
    }
  }

  Future<void> _submitOrder() async {
    final cart = context.read<CartProvider>();
    final menu = context.read<MenuProvider>();
    final offline = context.read<OfflineCheckoutProvider>();

    if (menu.timeSlots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Menu not loaded, please retry')),
      );
      return;
    }

    if (cart.lines.isEmpty) return;
    if (cart.selectedTimeSlot == null && cart.deliveryType != 'on_site') {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a time slot')));
      return;
    }

    if (cart.deliveryType == 'delivery' && cart.selectedZone == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a delivery zone')),
      );
      return;
    }

    if (_paymentMethod == 'mobile_money') {
      if (_mmPhoneCtrl.text.trim().length < 6) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid Mobile Money number')),
        );
        return;
      }
    }

    setState(() => _submitting = true);

    try {
      final orderPayload = <String, dynamic>{
        'timeSlotId': cart.deliveryType == 'on_site' ? null : cart.selectedTimeSlot?.id,
        'timeSlotLabel': cart.deliveryType == 'on_site' ? null : cart.selectedTimeSlot?.label,
        'deliveryType': cart.deliveryType,
        'deliveryZoneId': cart.deliveryType == 'delivery'
            ? cart.selectedZone!.id
            : null,
        'items': cart.toOrderItemsPayload(),
      };
      orderPayload.removeWhere((_, v) => v == null);

      _lastSubmittedTotal = cart.totalPrice;
      await offline.enqueueCheckout(
        orderPayload: orderPayload,
        paymentMethod: _paymentMethod,
        paymentStatus: ['mobile_money', 'qr_pay'].contains(_paymentMethod) ? 'unpaid' : 'paid',
      );

      cart.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Order queued — it will be sent automatically.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final menu = context.watch<MenuProvider>();
    final offline = context.watch<OfflineCheckoutProvider>();

    final total = cart.totalPrice;
    final walletSelected = _paymentMethod == 'wallet';
    final hasWalletBalance = _walletBalance != null;
    final walletEnough =
        !walletSelected || (hasWalletBalance && _walletBalance! >= total);
    // For QR Pay, we don't strict block on balance, they can topup in line. But we can warn.
    final buttonLabel = walletSelected && !walletEnough
        ? 'Insufficient Wallet balance'
        : _buttonLabel();

    return Scaffold(
      backgroundColor: AppTokens.grey50,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // Cart Hero (SliverAppBar equivalent)
              SliverAppBar(
                expandedHeight: 160,
                pinned: true,
                backgroundColor: AppTokens.primary,
                iconTheme: const IconThemeData(color: Colors.white),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                  title: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Cart',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontSize: 22, // scale down for sliver title
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${cart.totalItems} item(s) · ${total.toStringAsFixed(0)} FCFA',
                        style: const TextStyle(
                          color: AppTokens.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Cart Items & Payment options
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Offline job alert
                      if (offline.pendingCount > 0) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTokens.warning.withValues(alpha: 25),
                            border: Border.all(color: AppTokens.warning),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              if (offline.isProcessing)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              if (offline.isProcessing) const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${offline.pendingCount} pending order(s)',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                              TextButton(
                                onPressed: offline.isProcessing ? null : () => offline.processQueue(),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      // Cart Lines
                      if (cart.lines.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: Text('Your cart is empty.'),
                          ),
                        )
                      else ...[
                        const Text('ITEMS', style: TextStyle(fontWeight: FontWeight.w800, color: AppTokens.grey600, fontSize: 12)),
                        const SizedBox(height: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTokens.grey200),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: cart.lines.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final line = cart.lines[index];
                              return Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                line.item.name,
                                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                                              ),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  _QuantityBtn(
                                                    icon: Icons.remove,
                                                    onTap: () => cart.removeLine(line),
                                                  ),
                                                  Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                                    child: Text(
                                                      '${line.quantity}',
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.w800,
                                                        fontSize: 15,
                                                      ),
                                                    ),
                                                  ),
                                                  _QuantityBtn(
                                                    icon: Icons.add,
                                                    onTap: () => cart.incrementLine(line),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${line.unitTotal.toStringAsFixed(0)} F',
                                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppTokens.primaryDark),
                                        ),
                                      ],
                                    ),
                                    if (line.optionsLabel.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        line.optionsLabel,
                                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        IconButton(
                                          onPressed: () => cart.deleteLine(line),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: AppTokens.error,
                                            size: 22,
                                          ),
                                          tooltip: 'Remove',
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                        ),
                                        TextButton(
                                          onPressed: () => _editLineOptions(line),
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          ),
                                          child: const Text(
                                            'Edit options',
                                            style: TextStyle(
                                              color: AppTokens.primary,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      // Delivery Options
                      const Text('DELIVERY', style: TextStyle(fontWeight: FontWeight.w800, color: AppTokens.grey600, fontSize: 12)),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: cart.deliveryType,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.delivery_dining),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'delivery', child: Text('Delivery')),
                          DropdownMenuItem(value: 'pickup', child: Text('Takeaway')),
                          DropdownMenuItem(value: 'on_site', child: Text('On-site')),
                        ],
                        onChanged: (v) {
                          if (v != null) cart.setDeliveryType(v);
                        },
                      ),
                      const SizedBox(height: 12),
                      if (cart.deliveryType != 'on_site') ...[
                        DropdownButtonFormField<int>(
                          initialValue: cart.selectedTimeSlot?.id,
                          decoration: InputDecoration(
                            labelText: 'Time Slot',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                          items: menu.timeSlots.map((s) => DropdownMenuItem<int>(value: s.id, child: Text(s.label))).toList(),
                          onChanged: (id) {
                            if (id != null) cart.setTimeSlot(menu.timeSlots.firstWhere((s) => s.id == id));
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (cart.deliveryType == 'delivery')
                        DropdownButtonFormField<String>(
                          initialValue: cart.selectedZone?.id,
                          decoration: InputDecoration(
                            labelText: 'Delivery Zone',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                          items: menu.zones.map((z) => DropdownMenuItem<String>(value: z.id, child: Text(z.name))).toList(),
                          onChanged: (id) {
                            if (id != null) cart.setZone(menu.zones.firstWhere((z) => z.id == id));
                          },
                        ),
                      
                      const SizedBox(height: 24),
                      // Payment Methods
                      const Text('PAYMENT', style: TextStyle(fontWeight: FontWeight.w800, color: AppTokens.grey600, fontSize: 12)),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _paymentMethod,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.payment),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'mobile_money', child: Text('Mobile Money')),
                          DropdownMenuItem(value: 'wallet', child: Text('IUGB Wallet')),
                          DropdownMenuItem(value: 'qr_pay', child: Text('At Counter (QR)')),
                        ],
                        onChanged: _submitting ? null : (v) {
                          if (v != null) {
                            setState(() => _paymentMethod = v);
                            if (v == 'wallet' || v == 'qr_pay') _loadWalletBalance();
                          }
                        },
                      ),
                      if (_paymentMethod == 'mobile_money') ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _mmOperator,
                          decoration: InputDecoration(
                            labelText: 'Operator',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'mtn', child: Text('MTN')),
                            DropdownMenuItem(value: 'orange', child: Text('Orange')),
                            DropdownMenuItem(value: 'moov', child: Text('Moov')),
                            DropdownMenuItem(value: 'wave', child: Text('Wave')),
                          ],
                          onChanged: _submitting ? null : (v) {
                            if (v != null) setState(() => _mmOperator = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _mmPhoneCtrl,
                          enabled: !_submitting,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: 'Phone Number',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                        ),
                      ],
                      if (walletSelected) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTokens.grey200),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Wallet Balance', style: TextStyle(fontWeight: FontWeight.w600)),
                              if (_walletLoading)
                                const SizedBox(
                                  height: 16,
                                  width: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              else
                                Text(
                                  _walletBalance == null ? '-' : '${_walletBalance!.toStringAsFixed(0)} FCFA',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: walletEnough ? AppTokens.success : AppTokens.error,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!_walletLoading && hasWalletBalance && !walletEnough)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _paymentMethod == 'qr_pay' 
                                  ? 'Warning: Insufficient balance for this amount.' 
                                  : 'Insufficient balance to pay for this order.',
                              style: const TextStyle(color: AppTokens.error, fontSize: 13),
                            ),
                          ),
                      ],
                      const SizedBox(height: 120), // Padding for bottom floating button
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Floating Pay Button
          Positioned(
            left: 20,
            right: 20,
            bottom: 30,
            child: SizedBox(
              height: 64,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTokens.primaryDark,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  elevation: 10,
                  shadowColor: AppTokens.primaryDark.withValues(alpha: 128),
                ),
                onPressed: (_submitting || !walletEnough || cart.lines.isEmpty) ? null : _submitOrder,
                child: _submitting
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(buttonLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: AppTokens.accent, borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              '${total.toStringAsFixed(0)} F',
                              style: const TextStyle(color: AppTokens.primaryDark, fontWeight: FontWeight.w900),
                            ),
                          )
                        ],
                      ),
              ),
            ),
          )
        ],
      ),
    );
  }
}

class _QuantityBtn extends StatelessWidget {
  const _QuantityBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: AppTokens.grey200),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Icon(icon, size: 16, color: AppTokens.primary),
      ),
    );
  }
}
