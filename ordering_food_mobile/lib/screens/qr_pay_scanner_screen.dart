import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:dio/dio.dart';

import '../services/qrpay_service.dart';
import '../theme/app_tokens.dart';

/// Cashier (admin/staff) screen to scan a student's QR Code
/// and confirm payment in a single tap.
class QrPayScannerScreen extends StatefulWidget {
  const QrPayScannerScreen({super.key});

  @override
  State<QrPayScannerScreen> createState() => _QrPayScannerScreenState();
}

enum _ScanState { scanning, loading, confirming, success, error }

class _QrPayScannerScreenState extends State<QrPayScannerScreen> {
  final MobileScannerController _scannerCtrl = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  _ScanState _state = _ScanState.scanning;

  String? _scannedToken;
  Map<String, dynamic>? _tokenInfo;
  String? _errorMsg;
  Map<String, dynamic>? _chargeResult;

  bool _torchOn = false;

  @override
  void dispose() {
    _scannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _onCodeScanned(BarcodeCapture capture) async {
    final barcode = capture.barcodes.firstOrNull;
    final raw = barcode?.rawValue;
    if (raw == null || raw.isEmpty) return;
    if (_state != _ScanState.scanning) return;

    setState(() {
      _state = _ScanState.loading;
      _scannedToken = raw;
    });

    try {
      final svc = context.read<QrPayService>();
      final info = await svc.getTokenInfo(token: raw);
      setState(() {
        _tokenInfo = info;
        _state = _ScanState.confirming;
      });
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['error']?.toString() ??
          'Error reading QR code';
      setState(() {
        _errorMsg = msg;
        _state = _ScanState.error;
      });
    } catch (_) {
      setState(() {
        _errorMsg = 'Unexpected error';
        _state = _ScanState.error;
      });
    }
  }

  Future<void> _confirmCharge() async {
    if (_scannedToken == null) return;
    setState(() => _state = _ScanState.loading);

    try {
      final svc = context.read<QrPayService>();
      final result = await svc.charge(token: _scannedToken!);
      setState(() {
        _chargeResult = result;
        _state = _ScanState.success;
      });
    } on DioException catch (e) {
      final msg = (e.response?.data as Map?)?['error']?.toString() ??
          'Error charging wallet';
      setState(() {
        _errorMsg = msg;
        _state = _ScanState.error;
      });
    } catch (_) {
      setState(() {
        _errorMsg = 'Unexpected error';
        _state = _ScanState.error;
      });
    }
  }

  void _resetScan() {
    setState(() {
      _state = _ScanState.scanning;
      _scannedToken = null;
      _tokenInfo = null;
      _errorMsg = null;
      _chargeResult = null;
    });
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Payment'),
        backgroundColor: AppTokens.primary,
        actions: [
          if (_state == _ScanState.scanning)
            IconButton(
              onPressed: () {
                _scannerCtrl.toggleTorch();
                setState(() => _torchOn = !_torchOn);
              },
              icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
              tooltip: 'Flashlight',
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    return switch (_state) {
      _ScanState.scanning => _buildScanner(),
      _ScanState.loading => _buildLoading(),
      _ScanState.confirming => _buildConfirm(),
      _ScanState.success => _buildSuccess(),
      _ScanState.error => _buildError(),
    };
  }

  // ── Scanner camera ────────────────────────────────────────────────────────
  Widget _buildScanner() {
    return Stack(
      children: [
        MobileScanner(
          controller: _scannerCtrl,
          onDetect: _onCodeScanned,
        ),
        // Overlay viseur
        Center(
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              border: Border.all(color: AppTokens.accent, width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        Positioned(
          bottom: 40,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 130),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Place the student\'s QR code in the frame',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Loading ────────────────────────────────────────────────────────────
  Widget _buildLoading() {
    return const Center(child: CircularProgressIndicator());
  }

  // ── Confirmation ──────────────────────────────────────────────────────────
  Widget _buildConfirm() {
    final info = _tokenInfo!;
    final name = info['name']?.toString() ?? '-';
    final email = info['email']?.toString() ?? '';
    final amount = (info['amount'] as num?)?.toDouble() ?? 0;
    final balance = (info['balance'] as num?)?.toDouble() ?? 0;
    final sufficient = info['sufficient'] == true;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Student card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.account_circle, size: 56, color: AppTokens.primary),
                    const SizedBox(height: 12),
                    Text(
                      name,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(email, style: const TextStyle(color: Colors.grey)),
                    ],
                    const Divider(height: 28),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Amount to charge',
                            style: TextStyle(fontSize: 15)),
                        Text(
                          '${amount.toStringAsFixed(0)} FCFA',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Current balance',
                            style: TextStyle(color: Colors.grey)),
                        Text(
                          '${balance.toStringAsFixed(0)} FCFA',
                          style: TextStyle(
                            color: sufficient ? Colors.green.shade700 : Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    if (!sufficient) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '\u26a0 Insufficient balance',
                          style: TextStyle(color: Colors.red),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Bouton confirmer
            FilledButton.icon(
              onPressed: sufficient ? _confirmCharge : null,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(
                sufficient
                    ? 'Confirm payment of ${amount.toStringAsFixed(0)} FCFA'
                    : 'Insufficient balance',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTokens.primary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(fontSize: 15),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _resetScan,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan another QR'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Success ────────────────────────────────────────────────────────────────
  Widget _buildSuccess() {
    final result = _chargeResult!;
    final amount = (result['amount'] as num?)?.toDouble() ?? 0;
    final newBalance = (result['newBalance'] as num?)?.toDouble() ?? 0;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_circle, size: 56, color: Colors.green.shade700),
            ),
            const SizedBox(height: 24),
            const Text(
              'Payment confirmed!',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '${amount.toStringAsFixed(0)} FCFA charged successfully',
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(
              'New balance: ${newBalance.toStringAsFixed(0)} FCFA',
              style: TextStyle(fontSize: 14, color: Colors.green.shade700),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _resetScan,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('New scan'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTokens.primary,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Error ────────────────────────────────────────────────────────────────
  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.error_outline, size: 56, color: Colors.red.shade700),
            ),
            const SizedBox(height: 20),
            Text(
              _errorMsg ?? 'Unknown error',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _resetScan,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: FilledButton.styleFrom(backgroundColor: AppTokens.primary),
            ),
          ],
        ),
      ),
    );
  }
}
