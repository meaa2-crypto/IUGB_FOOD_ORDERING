import '../api/api_client.dart';

class QrPayService {
  QrPayService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  /// Student: generates a QR token for the given amount (and potentially orderId).
  /// Returns { token, exp, amount, orderId }
  Future<Map<String, dynamic>> generateToken({required double amount, String? orderId}) async {
    final res = await _api.dio.post(
      '/api/qrpay/token',
      data: {
        'amount': amount,
        if (orderId != null) 'orderId': orderId,
      },
    );
    return (res.data as Map<String, dynamic>);
  }

  /// Cashier: retrieves info from a scanned token.
  /// Returns { name, email, amount, balance, sufficient }
  Future<Map<String, dynamic>> getTokenInfo({required String token}) async {
    final res = await _api.dio.get('/api/qrpay/info/$token');
    return (res.data as Map<String, dynamic>);
  }

  /// Cashier: confirms payment and debits the wallet.
  /// Returns { ok, amount, newBalance, transactionId }
  Future<Map<String, dynamic>> charge({required String token}) async {
    final res = await _api.dio.post(
      '/api/qrpay/charge',
      data: {'token': token},
    );
    return (res.data as Map<String, dynamic>);
  }
}
