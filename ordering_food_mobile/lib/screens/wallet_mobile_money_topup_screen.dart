import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/wallet_service.dart';
import '../theme/app_tokens.dart';

class WalletMobileMoneyTopupScreen extends StatefulWidget {
  const WalletMobileMoneyTopupScreen({super.key});

  @override
  State<WalletMobileMoneyTopupScreen> createState() =>
      _WalletMobileMoneyTopupScreenState();
}

class _WalletMobileMoneyTopupScreenState
    extends State<WalletMobileMoneyTopupScreen> {
  final _amountCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  String _operator = 'mtn';
  bool _submitting = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;

    final amount = double.tryParse(_amountCtrl.text.trim());
    final phone = _phoneCtrl.text.trim();

    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid amount')),
      );
      return;
    }

    if (phone.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid number')),
      );
      return;
    }

    setState(() {
      _submitting = true;
    });

    try {
      final svc = context.read<WalletService>();
      await svc.topUpMeSimulated(amount: amount, operator: _operator, phone: phone);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Top-up in progress (simulation)')),
      );
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error during top-up')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Top Up (Mobile Money)'),
        backgroundColor: AppTokens.primary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              initialValue: _operator,
              decoration: const InputDecoration(labelText: 'Operator'),
              items: const [
                DropdownMenuItem(value: 'mtn', child: Text('MTN')), 
                DropdownMenuItem(value: 'orange', child: Text('Orange')),
                DropdownMenuItem(value: 'moov', child: Text('Moov')),
                DropdownMenuItem(value: 'wave', child: Text('Wave')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _operator = v;
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile Money Number',
                hintText: 'e.g. 0700000000',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount (FCFA)',
                hintText: 'e.g. 5000',
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Top Up'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
