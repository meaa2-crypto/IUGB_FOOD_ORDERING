import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../services/user_service.dart';
import '../services/wallet_service.dart';


const _navy2  = Color(0xFF001A45);
const _navy   = Color(0xFF002B6B);
const _navyL  = Color(0xFFF0F4FA);
const _muted  = Color(0xFF6B7A99);
const _white  = Colors.white;
const _border = Color(0xFFE2E9F5);
const _text   = Color(0xFF0D1B3E);
const _red    = Color(0xFF8B1A1A);
const _gold   = Color(0xFFF5C518);

class WalletTopupScreen extends StatefulWidget {
  const WalletTopupScreen({super.key});

  @override
  State<WalletTopupScreen> createState() => _WalletTopupScreenState();
}

class _WalletTopupScreenState extends State<WalletTopupScreen> {
  final _userIdCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  Map<String, dynamic>? _foundUser;
  bool _submitting = false;
  bool _finding = false;
  
  List<Map<String, dynamic>> _recharges = [];
  bool _loadingHistory = false;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    if (!mounted) return;
    setState(() => _loadingHistory = true);
    
    try {
      final svc = context.read<WalletService>();
      final list = await svc.fetchAdminRechargeHistory();
      if (!mounted) return;
      setState(() => _recharges = list);
    } catch (e) {
      debugPrint('History error: $e');
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  @override
  void dispose() {
    _userIdCtrl.dispose();
    _emailCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _findByEmail() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      _showSnack('Invalid email', error: true);
      return;
    }

    setState(() {
      _finding = true;
      _foundUser = null;
    });

    try {
      final svc = context.read<UserService>();
      final user = await svc.getUserByEmail(email);
      if (!mounted) return;
      setState(() {
        _foundUser = user;
        _userIdCtrl.text = user['id']?.toString() ?? '';
      });
    } catch (_) {
      if (!mounted) return;
      _showSnack('User not found', error: true);
    } finally {
      if (mounted) setState(() => _finding = false);
    }
  }

  Future<void> _submit() async {
    final userId = _userIdCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim());

    if (userId.isEmpty) {
      _showSnack('Invalid User ID', error: true);
      return;
    }

    if (amount == null || amount <= 0) {
      _showSnack('Invalid amount', error: true);
      return;
    }

    setState(() => _submitting = true);

    try {
      final svc = context.read<WalletService>();
      await svc.topUpUser(userId: userId, amount: amount);
      if (!mounted) return;

      _showSnack('Top-up completed successfully', error: false);
      _amountCtrl.clear();
      _emailCtrl.clear();
      _userIdCtrl.clear();
      setState(() => _foundUser = null);
      
      // Refresh history
      _fetchHistory();
    } catch (_) {

      if (!mounted) return;
      _showSnack('Top-up error', error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showSnack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: error ? _red : _navy,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Wallet Top-up',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _navy2),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  width: 7, height: 7,
                  decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                const Text('Credit a student\'s wallet',
                  style: TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 32),
        
        Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: _white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _border),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 16, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Find Student', style: TextStyle(fontWeight: FontWeight.w800, color: _navy2, fontSize: 14)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          labelText: 'Email Address',
                          labelStyle: const TextStyle(color: _muted, fontSize: 13),
                          hintText: 'student@iugb.edu.ci',
                          hintStyle: const TextStyle(color: _border),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _navy, width: 2)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: (_submitting || _finding) ? null : _findByEmail,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _navyL,
                        foregroundColor: _navy,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _finding 
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _navy))
                          : const Icon(Icons.search_rounded, size: 20),
                    ),
                  ],
                ),

                if (_foundUser != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFF7F9FF), borderRadius: BorderRadius.circular(8), border: Border.all(color: _border)),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80), size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Student found: ${_foundUser!['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _navy2))),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 32),
                const Divider(color: _border),
                const SizedBox(height: 32),

                const Text('Top-up Amount', style: TextStyle(fontWeight: FontWeight.w800, color: _navy2, fontSize: 14)),
                const SizedBox(height: 12),
                TextField(
                  controller: _userIdCtrl,
                  keyboardType: TextInputType.text,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    labelText: 'Student Identifier (User ID)',
                    labelStyle: const TextStyle(color: _muted, fontSize: 13),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _navy, width: 2)),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _text),
                  decoration: InputDecoration(
                    labelText: 'Amount (FCFA)',
                    labelStyle: const TextStyle(color: _muted, fontSize: 13, fontWeight: FontWeight.w500),
                    hintText: '0',
                    hintStyle: const TextStyle(color: _border),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _navy, width: 2)),
                    prefixIcon: const Icon(Icons.account_balance_wallet_outlined, color: _muted),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: _white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: _submitting
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: _white))
                        : const Text('Confirm Top-up', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 48),
        
        // ── HISTORY SECTION ──
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Top-up History',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _navy2),
            ),
            IconButton(
              onPressed: _fetchHistory,
              icon: const Icon(Icons.refresh, size: 20, color: _navy),
            ),
          ],
        ),
        const SizedBox(height: 16),
        
        if (_loadingHistory && _recharges.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator(color: _navy)))
        else if (_recharges.isEmpty)
          _buildEmptyHistory()
        else
          _buildHistoryTable(),
        
        const SizedBox(height: 60),
      ],
    );
  }

  Widget _buildEmptyHistory() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(color: _white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _border)),
      child: const Column(
        children: [
          Icon(Icons.history_rounded, size: 48, color: _border),
          SizedBox(height: 12),
          Text('No top-ups recorded.', style: TextStyle(color: _muted, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildHistoryTable() {
    return Card(
      elevation: 0,
      color: _white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: _border)),
      child: Column(
        children: _recharges.map((r) {
          final dateStr = r['createdAt'] ?? '';
          final date = DateTime.tryParse(dateStr) ?? DateTime.now();
          final fmtDate = DateFormat('dd/MM/yyyy HH:mm').format(date);
          final isLast = _recharges.indexOf(r) == _recharges.length - 1;

          return Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                leading: CircleAvatar(
                  backgroundColor: _navyL,
                  child: const Icon(Icons.person_rounded, color: _navy, size: 20),
                ),
                title: Text(r['studentName'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _navy2)),
                subtitle: Text('${r['studentEmail']}\n$fmtDate', style: const TextStyle(fontSize: 12, color: _muted)),
                trailing: Text('+ ${_fmtNum((r['amount'] as num).toInt())} F',
                  style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.w900, fontSize: 16),
                ),
                isThreeLine: true,
              ),
              if (!isLast) const Divider(height: 1, indent: 70, color: _border),
            ],
          );
        }).toList(),
      ),
    );
  }

  String _fmtNum(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('\u00A0');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}
