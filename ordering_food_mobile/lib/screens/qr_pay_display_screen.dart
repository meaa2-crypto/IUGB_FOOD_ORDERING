import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:dio/dio.dart';

import '../services/qrpay_service.dart';
import '../theme/app_tokens.dart';

/// Student screen to pay at the counter via QR Code.
/// Step 1: Amount entry.
/// Step 2: QR Code display with countdown.
class QrPayDisplayScreen extends StatefulWidget {
  final String? orderId;
  final double? amount;
  const QrPayDisplayScreen({super.key, this.orderId, this.amount});

  @override
  State<QrPayDisplayScreen> createState() => _QrPayDisplayScreenState();
}

class _QrPayDisplayScreenState extends State<QrPayDisplayScreen> {
  // ── Step 1 : entry ──
  final _amountController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // ── Step 2 : QR displayed ──
  bool _showQr = false;
  bool _loading = false;
  String? _token;
  double? _amount;
  Timer? _countdownTimer;
  int _remainingSecs = 0;
  bool _expired = false;
  String? _error;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.orderId != null && widget.amount != null) {
      _amountController.text = widget.amount!.toStringAsFixed(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _generateQr(forceAmount: widget.amount, forceOrderId: widget.orderId);
      });
    }
  }

  Future<void> _generateQr({double? forceAmount, String? forceOrderId}) async {
    if (forceAmount == null) {
      if (!(_formKey.currentState?.validate() ?? false)) return;
    }

    final amount = forceAmount ?? double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final svc = context.read<QrPayService>();
      final data = await svc.generateToken(amount: amount, orderId: forceOrderId ?? widget.orderId);

      final token = data['token']?.toString() ?? '';
      final expMs = data['exp'];
      final exp = DateTime.fromMillisecondsSinceEpoch(
        (expMs is int) ? expMs : int.parse(expMs.toString()),
      );

      _startCountdown(exp);

      setState(() {
        _token = token;
        _amount = amount;
        _showQr = true;
        _expired = false;
        _loading = false;
      });
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['error']?.toString() ??
          'Connection error';
      setState(() {
        _error = msg;
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _error = 'An error occurred';
        _loading = false;
      });
    }
  }

  void _startCountdown(DateTime exp) {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final remaining = exp.difference(DateTime.now()).inSeconds;
      if (remaining <= 0) {
        setState(() {
          _remainingSecs = 0;
          _expired = true;
        });
        _countdownTimer?.cancel();
      } else {
        setState(() => _remainingSecs = remaining);
      }
    });
    _remainingSecs = exp.difference(DateTime.now()).inSeconds;
  }

  void _reset() {
    _countdownTimer?.cancel();
    setState(() {
      _showQr = false;
      _token = null;
      _amount = null;
      _expired = false;
      _error = null;
    });
  }

  String _formatCountdown(int secs) {
    final m = secs ~/ 60;
    final s = secs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pay at Counter'),
        backgroundColor: AppTokens.primary,
        leading: (_showQr && widget.amount == null)
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: _reset,
              )
            : null,
      ),
      body: _showQr ? _buildQrStep() : _buildAmountStep(),
    );
  }

  // Step 1 — Amount entry
  Widget _buildAmountStep() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.qr_code_2, size: 72, color: AppTokens.primary),
              const SizedBox(height: 24),
              const Text(
                'How much would you like to pay?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'The cashier just needs to scan your QR Code.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 32),
              TextFormField(
                controller: _amountController,
                readOnly: widget.amount != null,
                autofocus: widget.amount == null,
                keyboardType: const TextInputType.numberWithOptions(decimal: false),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(
                  hintText: '0',
                  suffixText: 'FCFA',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                ),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  if (n == null || n <= 0) return 'Enter a valid amount';
                  if (n > 500000) return 'Amount too high';
                  return null;
                },
              ),
              const SizedBox(height: 24),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Colors.red.shade700),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              FilledButton.icon(
                onPressed: _loading ? null : _generateQr,
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.qr_code),
                label: Text(_loading ? 'Generating...' : 'Generate QR Code'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 16),
                ),
              ),
            ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Step 2 — QR Code displayed
  Widget _buildQrStep() {
    final isExpired = _expired;
    final token = _token ?? '';
    final amount = _amount ?? 0;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.orderId != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTokens.grey100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Order #${widget.orderId}',
                  style: TextStyle(
                    color: AppTokens.primaryDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            // Montant
            Text(
              '${amount.toStringAsFixed(0)} FCFA',
              style: const TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                color: AppTokens.primary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Show this QR Code to the cashier',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),

            // QR Code
            AnimatedOpacity(
              opacity: isExpired ? 0.25 : 1.0,
              duration: const Duration(milliseconds: 300),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTokens.grey200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: QrImageView(
                  data: token,
                  version: QrVersions.auto,
                  size: 240,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Countdown ou message d'expiration
            if (!isExpired) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: _remainingSecs < 30 ? Colors.red : Colors.grey,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Expires in ${_formatCountdown(_remainingSecs)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _remainingSecs < 30 ? Colors.red : Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: const Text(
                  '⏱ QR Code expired',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _generateQr(forceAmount: widget.amount, forceOrderId: widget.orderId),
                icon: const Icon(Icons.refresh),
                label: const Text('Renew QR Code'),
              ),
            ],

            if (widget.orderId == null) ...[
              const SizedBox(height: 24),
              TextButton(
                onPressed: _reset,
                child: const Text('Change amount'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
