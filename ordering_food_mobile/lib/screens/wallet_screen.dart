import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/wallet_service.dart';
import 'wallet_mobile_money_topup_screen.dart';
import '../theme/app_tokens.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  double? _balance;
  late Future<List<Map<String, dynamic>>> _txFuture;

  @override
  void initState() {
    super.initState();
    _txFuture = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final svc = context.read<WalletService>();
    final b = await svc.getMyBalance();
    final txs = await svc.listMyTransactions(limit: 50);
    if (mounted) {
      setState(() {
        _balance = b;
      });
    }
    return txs;
  }

  Future<void> _refresh() async {
    setState(() {
      _txFuture = _load();
    });
    await _txFuture;
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    final s = raw.toString();
    return DateTime.tryParse(s);
  }

  String _formatDate(dynamic raw) {
    final dt = _parseDate(raw);
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _txTitle(Map<String, dynamic> tx) {
    final type = tx['type']?.toString() ?? '-';
    if (type == 'debit') return 'Payment';
    if (type == 'topup') return 'Top-up';
    return type;
  }

  String _txAmount(Map<String, dynamic> tx) {
    final type = tx['type']?.toString() ?? '';
    final amt = tx['amount'] != null ? double.tryParse(tx['amount'].toString()) : null;
    if (amt == null) return '-';
    final sign = type == 'debit' ? '-' : '+';
    return '$sign${amt.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTokens.grey50,
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _txFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Loading error'),
                  TextButton(onPressed: _refresh, child: const Text('Retry'))
                ],
              ),
            );
          }

          final txs = snapshot.data ?? const [];

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                // .wallet-hero
                Container(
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
                            'My Wallet',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white, fontSize: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      const Text(
                        'Main Balance',
                        style: TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _balance == null ? '-' : '${_balance!.toStringAsFixed(0)} FCFA',
                        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                              color: Colors.white,
                              fontSize: 42,
                              letterSpacing: 1,
                            ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTokens.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Active',
                          style: TextStyle(color: AppTokens.primaryDark, fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 30),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppTokens.primaryDark,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              onPressed: () async {
                                final refreshed = await Navigator.of(context).push<bool>(
                                  MaterialPageRoute(
                                    builder: (_) => const WalletMobileMoneyTopupScreen(),
                                  ),
                                );
                                if (refreshed == true) await _refresh();
                              },
                              icon: const Icon(Icons.add, size: 20),
                              label: const Text('Top Up (Mobile Money)', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                
                // Transactions list
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Latest Transactions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                      if (txs.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('No transactions.', style: TextStyle(color: AppTokens.grey600)),
                          ),
                        )
                      else
                        ...txs.map((tx) {
                          final type = tx['type']?.toString() ?? '';
                          final isTopup = type == 'topup';
                          final date = _formatDate(tx['created_at']);
                          final subtitleParts = <String>[];
                          final orderId = tx['order_id'];
                          if (orderId != null) subtitleParts.add('Cmd #$orderId');
                          if (date.isNotEmpty) subtitleParts.add(date);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTokens.grey200),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isTopup ? const Color(0xFFE6F7EE) : const Color(0xFFFDEAEA),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    isTopup ? Icons.arrow_downward : Icons.arrow_upward,
                                    color: isTopup ? AppTokens.success : AppTokens.error,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(_txTitle(tx), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                      if (subtitleParts.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(subtitleParts.join(' · '), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                      ]
                                    ],
                                  ),
                                ),
                                Text(
                                  '${_txAmount(tx)} F',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                    color: isTopup ? AppTokens.success : AppTokens.grey900,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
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
