import '../api/api_client.dart';

class ReviewService {
  ReviewService({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<String> createReview({
    required String orderId,
    required int rating,
    String? comment,
  }) async {
    final res = await _api.dio.post(
      '/api/orders/$orderId/review',
      data: {
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      },
    );

    final data = res.data as Map<String, dynamic>;
    return data['id']?.toString() ?? '';
  }
}
