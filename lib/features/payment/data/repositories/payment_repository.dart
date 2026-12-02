import 'package:dio/dio.dart';
import '../../../../core/network/api_client.dart';

class PaymentRepository {
  final ApiClient _apiClient = ApiClient();

  /// Creates a Stripe Payment Intent on the backend and returns the client secret.
  ///
  /// [amount] is the amount in major currency units (e.g., LKR 500 -> backend converts to minor units).
  /// [currency] defaults to 'lkr'.
  /// [metadata] optional map of additional metadata.
  Future<String> createPaymentIntent({
    required num amount,
    String currency = 'lkr',
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/payment/intent',
        data: {
          'amount': amount,
          'currency': currency,
          'metadata': metadata ?? {},
        },
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data['clientSecret'] as String;
      }
      throw Exception('Failed to create payment intent');
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ?? 'Failed to initialize payment',
      );
    }
  }
}
