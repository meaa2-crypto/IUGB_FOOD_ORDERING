import 'dart:async';

import '../utils/platform_helpers.dart';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../providers/auth_provider.dart';
import '../services/admin_service.dart';
import '../services/order_service.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/push_notifications_service.dart';
import '../services/socket_service.dart';
import '../widgets/status_chip.dart';
import 'admin_order_details_screen.dart';
import 'delivery_zones_management_screen.dart';
import 'menu_items_management_screen.dart';
import 'wallet_topup_screen.dart';
import 'qr_pay_scanner_screen.dart';
import 'weekly_menu_screen.dart';


// ─────────────────────────────────────────────
//  COLOUR CONSTANTS  (matching ui.ux.html)
// ─────────────────────────────────────────────
const _navy      = Color(0xFF002B6B);
const _navy2     = Color(0xFF001A45);
const _navyL     = Color(0xFFEEF4FF);
const _gold      = Color(0xFFF5C518);
const _bg        = Color(0xFFF0F3FA);
const _white     = Colors.white;
const _text      = Color(0xFF0D1B3E);
const _muted     = Color(0xFF6B7A99);
const _border    = Color(0xFFE2E9F5);
const _green     = Color(0xFF0A5C38);
const _greenbg   = Color(0xFFE6F7EE);
const _red       = Color(0xFF8B1A1A);
const _redbg     = Color(0xFFFFEAEA);
const _sidebarBg = Color(0xFFF7F9FF);

// ─────────────────────────────────────────────
//  SCREEN
// ─────────────────────────────────────────────
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  // Active sidebar section
  _Section _section = _Section.orders;

  // Orders state
  String? _statusFilter;
  List<Map<String, dynamic>>? _orders;
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  int _pendingCount = 0;

  // Export
  bool _exporting = false;

  // Realtime
  StreamSubscription? _socketSub;
  Timer? _debounce;
  List<String> _knownOrderIds = [];
  final AudioPlayer _audioPlayer = AudioPlayer();

  // Date/time
  late String _dateLabel;
  late String _timeLabel;
  Timer? _clockTimer;
  Timer? _pollingTimer;

  // ── lifecycle ──

  @override
  void initState() {
    super.initState();
    _tick();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) => _silentRefresh());
    _refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) => _wireRealtime());
  }

  void _tick() {
    final now = DateTime.now();
    final days   = ['Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'];
    final months = ['January','February','March','April','May','June','July','August','September','October','November','December'];
    setState(() {
      _dateLabel = '${days[now.weekday % 7]} ${now.day} ${months[now.month - 1]} ${now.year}';
      _timeLabel = '${now.hour.toString().padLeft(2,'0')}:${now.minute.toString().padLeft(2,'0')}';
    });
  }

  void _wireRealtime() {
    _socketSub?.cancel();
    final socket = context.read<SocketService>();
    _socketSub = socket.events.listen((evt) {
      final t = evt['type']?.toString() ?? '';
      if (['order.created','order.updated','payment.updated','delivery.updated'].contains(t)) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 500), _silentRefresh);
      }
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _debounce?.cancel();
    _clockTimer?.cancel();
    _pollingTimer?.cancel();
    super.dispose();
  }

  // ── data loaders ──

  Future<List<Map<String, dynamic>>> _loadOrders() =>
      context.read<OrderService>().listOrders(status: _statusFilter);

  Future<Map<String, dynamic>> _loadStats() =>
      context.read<AdminService>().getStats(days: 7);

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final list = await _loadOrders();
      final stats = await _loadStats();
      
      final newIds = list.map((o) => o['orderID']?.toString() ?? '').toList();
      if (_knownOrderIds.isNotEmpty) {
        final added = newIds.where((id) => id.isNotEmpty && !_knownOrderIds.contains(id)).toList();
        if (added.isNotEmpty) {
          _audioPlayer.play(AssetSource('sounds/notification.mp3'));
          context.read<PushNotificationsService>().showLocalNotification(
            title: 'New Order!',
            body: '${added.length} new order(s) received.',
          );
        }
      }
      _knownOrderIds = newIds;

      if (!mounted) return;
      setState(() {
        _orders = list;
        _stats = stats;
        _isLoading = false;
        _pendingCount = _calcPending(list);
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  int _calcPending(List<Map<String, dynamic>> list) {
    return list.where((o) {
      final st = (o['status'] ?? '').toString().toLowerCase();
      return st == 'pending' || st == 'in_progress' || st == 'preparing';
    }).length;
  }

  Future<void> _silentRefresh() async {
    if (!mounted || _exporting) return;
    try {
      final newOrders = await _loadOrders();
      final newStats = await _loadStats();
      if (!mounted) return;

      final newIds = newOrders.map((o) => o['orderID']?.toString() ?? '').toList();
      if (_knownOrderIds.isNotEmpty) {
        final added = newIds.where((id) => id.isNotEmpty && !_knownOrderIds.contains(id)).toList();
        if (added.isNotEmpty) {
          _audioPlayer.play(AssetSource('sounds/notification.mp3'));
          context.read<PushNotificationsService>().showLocalNotification(
            title: 'New Order!',
            body: '${added.length} new order(s) received.',
          );
        }
      }
      _knownOrderIds = newIds;

      setState(() {
        _orders = newOrders;
        _stats = newStats;
        _pendingCount = _calcPending(newOrders);
      });
    } catch (_) {
      // Fail silently in background
    }
  }

  // ── export ──

  Future<void> _exportCsv() async {
    setState(() => _exporting = true);
    try {
      final api = context.read<ApiClient>();
      final response = await api.dio.get<List<int>>(
        '/api/admin/export/csv',
        queryParameters: {'period': 'today'},
        options: Options(responseType: ResponseType.bytes),
      );

      if (!mounted) return;

      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        _showSnack('No data to export');
        return;
      }

      // Trigger cross-platform download
      final stamp = DateTime.now().toIso8601String().substring(0, 10).replaceAll('-', '');
      final fileName = 'orders_iugb_today_$stamp.csv';
      
      downloadCsv(bytes, fileName);

      _showSnack('CSV export downloaded ✓', success: true);

      _showSnack('CSV export downloaded ✓', success: true);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data as Map)['message']?.toString() ?? 'Server error'
          : 'Export error (${e.response?.statusCode ?? 'network'})';
      _showSnack(msg);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Export error');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showSnack(String msg, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: success ? _navy : _red,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  // ──────────────────────────────────────────
  //  TOP BAR
  // ──────────────────────────────────────────
  Widget _topBar(bool isWide) {
    final auth = context.read<AuthProvider>();
    final initials = (auth.user?.name ?? 'AD')
        .split(' ')
        .map((e) => e.isNotEmpty ? e[0] : '')
        .take(2)
        .join()
        .toUpperCase();

    return Container(
      height: 58,
      color: _navy2,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          if (!isWide)
            Builder(
              builder: (c) => IconButton(
                icon: const Icon(Icons.menu, color: Colors.white, size: 22),
                onPressed: () => Scaffold.of(c).openDrawer(),
                padding: EdgeInsets.zero,
              ),
            ),


          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('IUGB Food Services',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
              ),
              Row(
                children: [
                  Text(
                    'Admin Panel · $_dateLabel',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 10),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 4, height: 4,
                          decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 4),
                        const Text('LIVE', style: TextStyle(color: Color(0xFF4ADE80), fontSize: 8, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          const Spacer(),

          if (isWide) ...[
            _topNavPill('Dashboard', active: true),
            _topNavPill('Notifications', badge: '$_pendingCount'),
            _topNavPill('Settings'),
            const SizedBox(width: 6),
          ],

          // Avatar
          Container(
            width: 36, height: 36,
            decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(initials,
              style: const TextStyle(color: _navy2, fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topNavPill(String label, {bool active = false, String? badge}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: active ? Colors.white.withValues(alpha: 0.13) : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : Colors.white.withValues(alpha: 0.5),
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              fontSize: 12,
            ),
          ),
          if (badge != null && badge != '0') ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: _gold,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(badge,
                style: const TextStyle(color: _navy2, fontSize: 9, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ──────────────────────────────────────────
  //  SIDEBAR
  // ──────────────────────────────────────────
  Widget _sidebar() {
    return Container(
      width: 210,
      color: _sidebarBg,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        children: [
          _sideLabel('Management'),
          _sideItem(_Section.orders, Icons.grid_view_rounded, 'Orders',
              badge: _pendingCount > 0 ? '$_pendingCount' : null, badgeDanger: true),
          _sideItem(_Section.menu,       Icons.menu_book_rounded,       'Menu & Dishes'),
          _sideItem(_Section.weekly,     Icons.calendar_view_week_rounded, 'Weekly Menu'),
          _sideItem(_Section.wallets,    Icons.account_balance_wallet_outlined, 'Wallets', badge: '+'),
          _sideItem(_Section.scanner,    Icons.qr_code_scanner_rounded, 'QR Scanner'),
          _sideItem(_Section.stats,      Icons.bar_chart_rounded,       'Statistics'),

          const SizedBox(height: 18),
          _sideLabel('Config'),
          _sideItem(_Section.zones,      Icons.my_location_outlined,    'Delivery Zones'),
          _sideItem(_Section.couriers,   Icons.delivery_dining_outlined, 'Couriers'),
          _sideItemAction(Icons.download_rounded, 'Export CSV', onTap: _exportCsv),

          const SizedBox(height: 60),
          _sideItemAction(Icons.logout_rounded, 'Sign Out',
              textColor: _red,
              iconColor: _red,
              onTap: () => context.read<AuthProvider>().logout()),
        ],
      ),
    );
  }

  Widget _sideLabel(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Text(label,
        style: const TextStyle(
          color: _muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.6,
        ),
      ),
    );
  }

  Widget _sideItem(_Section sec, IconData icon, String label,
      {String? badge, bool badgeDanger = false}) {
    final active = _section == sec;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() => _section = sec);
        if (sec == _Section.orders) _refresh();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: active ? _navy : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: active
              ? [BoxShadow(color: _navy.withValues(alpha: 0.2), blurRadius: 8, offset: const Offset(0, 2))]
              : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: active ? Colors.white : _muted),
            const SizedBox(width: 9),
            Expanded(
              child: Text(label,
                style: TextStyle(
                  fontSize: 13, fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? Colors.white : const Color(0xFF0D1B3E),
                ),
              ),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeDanger
                      ? (active ? Colors.white.withValues(alpha: 0.18) : _redbg)
                      : (active ? Colors.white.withValues(alpha: 0.18) : const Color(0xFFFFF8DC)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(badge,
                  style: TextStyle(
                    fontSize: 9, fontWeight: FontWeight.w900,
                    color: badgeDanger
                        ? (active ? Colors.white : _red)
                        : (active ? Colors.white : const Color(0xFFC89A00)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sideItemAction(IconData icon, String label,
      {required VoidCallback onTap, Color? textColor, Color? iconColor}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 15, color: iconColor ?? _muted),
            const SizedBox(width: 9),
            Text(label,
              style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w500,
                color: textColor ?? const Color(0xFF0D1B3E),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────
  //  BODY DISPATCHER
  // ──────────────────────────────────────────
  Widget _body() {
    switch (_section) {
      case _Section.orders:
        return _ordersSection();
      case _Section.menu:
        return const MenuItemsManagementScreen();
      case _Section.weekly:
        return const WeeklyMenuScreen();
      case _Section.wallets:
        return const WalletTopupScreen();
      case _Section.stats:
        return _statsSection();
      case _Section.zones:
        return const DeliveryZonesManagementScreen();
      case _Section.scanner:
        return const QrPayScannerScreen();
      case _Section.couriers:

        return _couriersSection();
    }
  }

  // ──────────────────────────────────────────
  //  ORDERS SECTION
  // ──────────────────────────────────────────
  Widget _ordersSection() {
    return RefreshIndicator(
      onRefresh: _refresh,
      color: _navy,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Real-time Orders',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _navy2),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 7, height: 7,
                        decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text('$_dateLabel · $_timeLabel · Auto-refresh',
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _statCards(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _OrdersToolbarHeaderDelegate(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 0),
                child: _ordersToolbarStickyCard(),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
            sliver: SliverToBoxAdapter(
              child: _ordersTableCard(),
            ),
          ),
        ],
      ),
    );
  }

  // ── stat cards ──
  Widget _statCards() {
    if (_isLoading && _orders == null) {
      return const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator(color: _navy, strokeWidth: 3)),
      );
    }

    final list = _orders ?? [];
    final now = DateTime.now();
    final last24h = now.subtract(const Duration(hours: 24));

    int deliveredCount = 0;
    int totalRecent = 0;
    double revenue = 0.0;

    for (final o in list) {
      final status = (o['status'] ?? '').toString().toLowerCase();
      final createdS = (o['createdAt'] ?? o['created_at'])?.toString();
      if (createdS == null) continue;

      final created = DateTime.tryParse(createdS)?.toLocal();
      if (created == null) continue;

      final isRecent = created.isAfter(last24h);

      if (isRecent) {
        totalRecent++;
        if (status == 'delivered' || status == 'picked_up') {
          deliveredCount++;
          final priceRaw = o['totalPrice'] ?? o['total_price'];
          if (priceRaw != null) {
            revenue += double.tryParse(priceRaw.toString()) ?? 0.0;
          }
        }
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 800;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              SizedBox(
                width: isWide ? (constraints.maxWidth - 42) / 4 : 220,
                child: _statCard(
                  label: 'ORDERS\nLAST 24H',
                  value: '$totalRecent',
                  delta: '+18% vs yesterday',
                  icon: Icons.restaurant_outlined,
                  accent: true,
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: isWide ? (constraints.maxWidth - 42) / 4 : 220,
                child: _statCard(
                  label: 'REVENUE (LAST 24H)',
                  value: _fmtNum(revenue.toInt()),
                  delta: '+12% ↑',
                  icon: Icons.monetization_on_outlined,
                  deltaGreen: true,
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: isWide ? (constraints.maxWidth - 42) / 4 : 220,
                child: _statCard(
                  label: 'PENDING',
                  value: '$_pendingCount',
                  delta: 'to process!',
                  icon: Icons.hourglass_top_rounded,
                  deltaOrange: true,
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: isWide ? (constraints.maxWidth - 42) / 4 : 220,
                child: _statCard(
                  label: 'DELIVERED\nLAST 24H',
                  value: '$deliveredCount',
                  delta: 'Completed',
                  icon: Icons.check_circle_outline_rounded,
                  deltaGreen: true,
                  iconGreen: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required String delta,
    required IconData icon,
    bool accent = false,
    bool deltaGreen = false,
    bool deltaOrange = false,
    bool iconGreen = false,
  }) {
    final bg = accent ? _navy : _white;
    final labelColor = accent ? Colors.white.withValues(alpha: 0.45) : _muted;
    final valueColor = accent ? _gold : _navy2;
    Color deltaColor;
    if (accent) {
      deltaColor = Colors.white.withValues(alpha: 0.5);
    } else if (deltaOrange) {
      deltaColor = const Color(0xFFC45A00);
    } else if (deltaGreen) {
      deltaColor = _green;
    } else {
      deltaColor = _muted;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: accent ? null : Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: accent
                ? _navy.withValues(alpha: 0.22)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon,
            size: 20,
            color: iconGreen
                ? const Color(0xFF4ADE80)
                : (accent ? Colors.white.withValues(alpha: 0.6) : _muted),
          ),
          const SizedBox(height: 10),
          Text(label,
            style: TextStyle(
              fontSize: 9, fontWeight: FontWeight.w800,
              color: labelColor, letterSpacing: 0.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(value,
            style: TextStyle(
              fontSize: 30, fontWeight: FontWeight.w900,
              color: valueColor, height: 1.0,
            ),
          ),
          const SizedBox(height: 5),
          Text(delta,
            style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: deltaColor,
            ),
          ),
        ],
      ),
    );
  }

  // ── orders: sticky toolbar (title + filter + export) + scrollable table ──
  /// Same gradient as the table headers (visual consistency).
  static const LinearGradient _kOrdersTableHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF0F4FC), Color(0xFFE8EEF8)],
  );

  Widget _ordersToolbarStickyCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: _kOrdersTableHeaderGradient,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        border: Border(
          top: BorderSide(color: _border),
          left: BorderSide(color: _border),
          right: BorderSide(color: _border),
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Wrap(
              spacing: 12, runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Order List',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _navy2),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.88),
                        border: Border.all(color: _border),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: _statusFilter,
                          hint: const Text('All statuses ▾',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _text),
                          ),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _text),
                          borderRadius: BorderRadius.circular(10),
                          items: const [
                            DropdownMenuItem(value: null,        child: Text('All statuses')),
                            DropdownMenuItem(value: 'pending',   child: Text('⏳ Pending')),
                            DropdownMenuItem(value: 'in_progress', child: Text('🍳 In progress')),
                            DropdownMenuItem(value: 'preparing', child: Text('🍳 Preparing')),
                            DropdownMenuItem(value: 'out_for_delivery', child: Text('🛵 Out for delivery')),
                            DropdownMenuItem(value: 'picked_up', child: Text('🛍️ Picked up')),
                            DropdownMenuItem(value: 'delivered', child: Text('✅ Delivered')),
                          ],
                          onChanged: (v) {
                            setState(() { _statusFilter = v; });
                            _refresh();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: 'Test sound',
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: _navyL,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.volume_up_rounded, color: _navy),
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                          onPressed: () {
                            _audioPlayer.play(AssetSource('sounds/notification.mp3'));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Sound test activated...'), duration: Duration(seconds: 1)),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: _exporting ? null : _exportCsv,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _navy2,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                      ),
                      icon: _exporting
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.download_rounded, size: 15),
                      label: const Text('Export CSV',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: _border),
        ],
      ),
    );
  }

  Widget _ordersTableCard() {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        border: const Border(
          left: BorderSide(color: _border),
          right: BorderSide(color: _border),
          bottom: BorderSide(color: _border),
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12)],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final minW = 1000.0;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: minW,
                  maxWidth: constraints.maxWidth > minW ? constraints.maxWidth : minW,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        gradient: _kOrdersTableHeaderGradient,
                        border: const Border(
                          bottom: BorderSide(color: Color(0xFFD8E0ED)),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                      child: const Row(
                        children: [
                           Expanded(flex: 28, child: Text('ORDER',    style: _kHdr)),
                          Expanded(flex: 22, child: Text('STUDENT',   style: _kHdr)),
                          Expanded(flex: 20, child: Text('ITEM(S)',   style: _kHdr)),
                          Expanded(flex: 22, child: Text('STATUS',    style: _kHdr)),
                          Expanded(flex: 18, child: Text('PAYMENT',   style: _kHdr)),
                          Expanded(flex: 18, child: Text('DELIVERY',  style: _kHdr)),
                          Expanded(flex: 18, child: Text('AMOUNT',    style: _kHdr)),
                          Expanded(flex: 12, child: Text('TIME',      style: _kHdr)),
                          Expanded(flex: 18, child: Text('ACTION',    style: _kHdr, textAlign: TextAlign.center)),
                        ],
                      ),
                    ),
                    if (_isLoading && _orders == null)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator(color: _navy)),
                      )
                    else if (_orders == null || _orders!.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: Text('No orders', style: TextStyle(color: _muted)),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _orders!.length,
                        itemBuilder: (context, i) {
                          final zebra = i.isEven;
                          return DecoratedBox(
                            decoration: BoxDecoration(
                              color: zebra ? const Color(0xFFFAFBFE) : Colors.white,
                              border: Border(
                                bottom: BorderSide(
                                  color: _border.withValues(alpha: 0.65),
                                ),
                              ),
                            ),
                            child: _orderRow(_orders![i]),
                          );
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // column header style
  static const _kHdr = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w800,
    color: Color(0xFF5A6B8A),
    letterSpacing: 0.8,
    height: 1.2,
  );

  Map<String, dynamic> _orderUserMap(Map<String, dynamic> o) {
    final u = o['user'] ?? o['User'];
    if (u is Map) return Map<String, dynamic>.from(u);
    return {};
  }

  List<dynamic> _orderItemsRaw(Map<String, dynamic> o) {
    final raw = o['orderItems'] ?? o['OrderItems'] ?? o['order_items'];
    if (raw is List) return raw;
    return [];
  }

  String _studentLine(Map<String, dynamic> user) {
    final n = user['name']?.toString().trim();
    if (n != null && n.isNotEmpty) return n;
    final e = user['email']?.toString().trim();
    if (e != null && e.isNotEmpty) return e;
    return '';
  }

  // ── single order row ──
  Widget _orderRow(Map<String, dynamic> o) {
    final id = (o['orderID'] ?? o['id']?.toString() ?? '-').toString();
    final user = _orderUserMap(o);
    final student = _studentLine(user);

    final items = _orderItemsRaw(o);
    String? dishName;
    int qty = 1;
    if (items.isNotEmpty && items.first is Map) {
      final line = items.first as Map;
      final mi = line['menuItem'] ?? line['MenuItem'] ?? line['menu_items'] ?? line['MenuItems'] ?? line['menu_item'];
      if (mi is Map) {
        dishName = mi['name']?.toString();
      }
      qty = int.tryParse(line['quantity']?.toString() ?? '1') ?? 1;
    }
    final extra = items.length > 1 ? items.length - 1 : 0;

    final total = double.tryParse(o['totalPrice']?.toString() ?? '0') ?? 0;

    final created = DateTime.tryParse(o['createdAt']?.toString() ?? '')?.toLocal();
    final timeStr = created != null
        ? '${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}'
        : '—';

    final status = (o['status'] ?? 'pending').toString().toLowerCase();

    final isPaid = status != 'pending';
    final payMode = (o['paymentMethod'] ?? o['payment_method'] ?? 'Wallet').toString();

    final dt = o['deliveryType'] ?? o['DeliveryType'];
    final delivTypeName = dt is Map
        ? (dt['name'] ?? '').toString()
        : (o['deliveryType'] ?? '').toString();
    final dtId = o['deliveryTypeID']?.toString() ?? '';
    final isDeliv = delivTypeName.toLowerCase().contains('livr') ||
        delivTypeName.toLowerCase().contains('deliver') ||
        dtId.contains('LIV') ||
        dtId.contains('DELIVER') ||
        status == 'out_for_delivery';
    final delRaw = o['Delivery'] ?? o['delivery'];
    final courierName = delRaw is Map
        ? (delRaw['Livreur']?['name'] ?? delRaw['livreur']?['name'])?.toString()
        : null;
    final delivLabel = isDeliv
        ? (courierName?.isNotEmpty == true ? courierName! : 'Delivery')
        : 'Pickup';

    String actLabel;
    Widget actIcon;
    Color actBg;
    if (status == 'delivered' || status == 'picked_up' || status == 'cancelled') {
      actLabel = 'View';
      actBg = _greenbg;
      actIcon = const Icon(Icons.visibility_outlined, size: 13, color: _green);
    } else if (status == 'out_for_delivery') {
      actLabel = 'Track';
      actBg = _navyL;
      actIcon = const Icon(Icons.near_me_outlined, size: 13, color: _navy);
    } else {
      actLabel = 'Manage';
      actBg = _navy;
      actIcon = const Icon(Icons.arrow_forward_rounded, size: 13, color: Colors.white);
    }
    final actTextColor = (status == 'delivered' || status == 'picked_up' || status == 'cancelled')
        ? _green
        : (status == 'out_for_delivery')
            ? _navy
            : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AdminOrderDetailsScreen(orderId: id)),
        ),
        hoverColor: const Color(0xFFF0F4FC),
        splashColor: _navy.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 28,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF3FB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFD5DFF0)),
                    ),
                    child: Text(
                      '#$id',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _navy2,
                        letterSpacing: 0.2,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 22,
                child: student.isEmpty
                    ? Row(
                        children: [
                          Icon(Icons.person_off_outlined, size: 15, color: _muted.withValues(alpha: 0.85)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Not provided',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: _muted.withValues(alpha: 0.95),
                                fontStyle: FontStyle.italic,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        student.length > 22 ? '${student.substring(0, 20)}…' : student,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _text),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
              Expanded(
                flex: 20,
                child: dishName == null || dishName.isEmpty
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(Icons.fastfood_outlined, size: 15, color: _muted.withValues(alpha: 0.75)),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '—',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: _muted.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dishName,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _text),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            extra > 0 ? '×$qty · +$extra more' : '×$qty',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _muted),
                          ),
                        ],
                      ),
              ),
              Expanded(
                flex: 22,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StatusChip(status: status, compact: true),
                ),
              ),
              Expanded(
                flex: 18,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7FB),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: const Color(0xFFE2E8F2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isPaid)
                        Row(
                          children: [
                            const Icon(Icons.verified_rounded, size: 14, color: _green),
                            const SizedBox(width: 5),
                            const Text(
                              'Paid',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _green),
                            ),
                          ],
                        )
                      else
                        const Row(
                          children: [
                            Icon(Icons.schedule_rounded, size: 14, color: Color(0xFFC45A00)),
                            SizedBox(width: 5),
                            Text(
                              'Pending',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFC45A00)),
                            ),
                          ],
                        ),
                      const SizedBox(height: 5),
                      Text(
                        payMode,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _navy2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 18,
                child: Row(
                  children: [
                    Icon(
                      isDeliv ? Icons.delivery_dining_rounded : Icons.storefront_outlined,
                      size: 16,
                      color: isDeliv ? _navy : _muted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        delivLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isDeliv ? FontWeight.w700 : FontWeight.w500,
                          color: isDeliv ? _navy2 : _muted,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 18,
                child: Text(
                  '${_fmtNum(total.toInt())}\u00A0F',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: _text,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Expanded(
                flex: 12,
                child: Text(
                  timeStr,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _muted),
                ),
              ),
              Expanded(
                flex: 18,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: actBg,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          actLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: actTextColor,
                          ),
                        ),
                        const SizedBox(width: 5),
                        actIcon,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────
  //  STATS SECTION (placeholder — delegates to admin service)
  // ──────────────────────────────────────────
  Widget _statsSection() {
    if (_isLoading && _stats == null) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator(color: _navy)),
      );
    }

    final data = _stats ?? {};
    final stats = data['stats'] ?? data;
    final tOrders = stats['totalOrders'] ?? 0;
    final tUsers  = stats['totalUsers'] ?? 0;
    final tRev    = double.tryParse(stats['totalRevenue']?.toString() ?? '0') ?? 0;
    final tItems  = stats['activeMenuItems'] ?? 0;

    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        const Text('Statistics', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _navy2)),
        const SizedBox(height: 4),
        Row(
          children: [
            Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle)),
            const SizedBox(width: 6),
            const Text('Application performance overview', style: TextStyle(fontSize: 12, color: _muted)),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _greenbg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                   Icon(Icons.sync, size: 10, color: _green),
                   SizedBox(width: 4),
                   Text('LIVE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: _green, letterSpacing: 0.5)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 600;
            return Wrap(
              spacing: 16, runSpacing: 16,
              children: [
                SizedBox(
                  width: isWide ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                  child: _statCardLong('Total Revenue', '${_fmtNum(tRev.toInt())} FCFA', Icons.monetization_on_rounded, _navy, true),
                ),
                SizedBox(
                  width: isWide ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                  child: _statCardLong('Total Orders', '$tOrders completed', Icons.restaurant_rounded, _gold, false),
                ),
                SizedBox(
                  width: isWide ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                  child: _statCardLong('Active Users', '$tUsers registered', Icons.people_alt_rounded, const Color(0xFF4ADE80), false),
                ),
                SizedBox(
                  width: isWide ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                  child: _statCardLong('Menu Catalog', '$tItems available', Icons.fastfood_rounded, const Color(0xFFFF9800), false),
                ),
              ],
            );
          }
        ),
      ],
    );
  }

  Widget _statCardLong(String title, String value, IconData icon, Color color, bool filled) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: filled ? color : _white,
        borderRadius: BorderRadius.circular(16),
        border: filled ? null : Border.all(color: _border),
        boxShadow: filled ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 4))] : [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: filled ? Colors.white.withValues(alpha: 0.15) : color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: filled ? _white : color, size: 28),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: filled ? Colors.white.withValues(alpha: 0.7) : _muted, fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(value, style: TextStyle(color: filled ? _white : _navy2, fontSize: 24, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────
  //  COURIERS SECTION  (lightweight placeholder)
  // ──────────────────────────────────────────
  Widget _couriersSection() {
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        const Text('Couriers', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _navy2)),
        const SizedBox(height: 4),
        const Text('Orders dispatched to a courier.',
          style: TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(height: 22),
        Container(
          decoration: BoxDecoration(
            color: _white, borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Builder(
            builder: (ctx) {
              if (_isLoading && _orders == null) {
                return const Padding(padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator(color: _navy)));
              }
              final list = (_orders ?? []).where((o) =>
                ['out_for_delivery','picked_up'].contains(
                  (o['status']??'').toString().toLowerCase())).toList();
              if (list.isEmpty) {
                return const Padding(padding: EdgeInsets.all(40),
                    child: Center(child: Text('No active couriers', style: TextStyle(color: _muted))));
              }
              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: _border),
                itemBuilder: (_, i) => _orderRow(list[i]),
              );
            },
          ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────
  //  BUILD
  // ──────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 820;

        final mainCol = Column(
          children: [
            _topBar(isWide),
            Expanded(
              child: Container(
                color: _bg,
                child: _body(),
              ),
            ),
          ],
        );

        if (isWide) {
          return Scaffold(
            backgroundColor: _bg,
            body: Row(
              children: [
                _sidebar(),
                Expanded(child: mainCol),
              ],
            ),
          );
        }

        // Mobile: drawer
        return Scaffold(
          backgroundColor: _bg,
          drawer: Drawer(
            width: 230,
            child: SafeArea(child: _sidebar()),
          ),
          body: mainCol,
        );
      },
    );
  }
}

/// Keeps "Order List", filter and export visible during vertical scrolling.
class _OrdersToolbarHeaderDelegate extends SliverPersistentHeaderDelegate {
  _OrdersToolbarHeaderDelegate({required this.child});

  final Widget child;

  static const double _extent = 104;

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Material(
      color: Colors.transparent,
      elevation: overlapsContent ? 2 : 0,
      shadowColor: Colors.black26,
      child: SizedBox(
        height: _extent,
        width: double.infinity,
        child: ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _OrdersToolbarHeaderDelegate oldDelegate) =>
      child != oldDelegate.child;
}

// ─────────────────────────────────────────────
//  ENUM
// ─────────────────────────────────────────────
enum _Section { orders, menu, weekly, wallets, scanner, stats, zones, couriers }

// ─────────────────────────────────────────────
//  HELPERS
// ─────────────────────────────────────────────

/// Formats an integer with space-thousand separators (e.g. 86500 → "86 500")
String _fmtNum(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('\u00A0'); // non-breaking space
    buf.write(s[i]);
  }
  return buf.toString();
}
