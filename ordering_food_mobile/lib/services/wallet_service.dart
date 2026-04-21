import '../api/api_client.dart';

class WalletService {
  WalletService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<Map<String, dynamic>> getMyWallet() async {
    final res = await _api.dio.get('/api/wallet/me');
    return (res.data as Map<String, dynamic>);
  }

  Future<double> getMyBalance() async {
    final data = await getMyWallet();
    final wallet = data['wallet'] as Map<String, dynamic>;
    return (wallet['balance'] as num).toDouble();
  }

  Future<List<Map<String, dynamic>>> listMyTransactions({
    int limit = 50,
  }) async {
    final res = await _api.dio.get(
      '/api/wallet/me/transactions',
      queryParameters: {'limit': limit},
    );
    final data = res.data as Map<String, dynamic>;
    final txs = data['transactions'];
    if (txs is List) {
      return txs
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  Future<void> topUpUser({required String userId, required double amount}) async {
    await _api.dio.post(
      '/api/wallet/topup',
      data: {'userId': userId, 'amount': amount},
    );
  }

  Future<void> topUpMeSimulated({
    required double amount,
    required String operator,
    required String phone,
  }) async {
    await _api.dio.post(
      '/api/wallet/me/topup',
      data: {'amount': amount, 'operator': operator, 'phone': phone},
    );
  }
  
  Future<List<Map<String, dynamic>>> fetchAdminRechargeHistory() async {
    final res = await _api.dio.get('/api/wallet/history/admin');
    final data = res.data as Map<String, dynamic>;
    final list = data['recharges'];
    if (list is List) {
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }
}
