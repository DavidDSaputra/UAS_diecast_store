import 'package:flutter/foundation.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/services/dio_client.dart';
import '../../domain/repositories/order_repository.dart';
import '../models/order_model.dart';

class OrderRepositoryImpl implements OrderRepository {
  @override
  Future<OrderModel> checkout({
    required String shippingAddress,
    String? notes,
    required String paymentMethod,
    required String otpCode,
    required String otpType,
  }) async {
    final payload = {
      'shipping_address': shippingAddress,
      'notes': notes ?? '',
      'payment_method': paymentMethod,
      'otp_code': otpCode,
      'otp_type': otpType,
    };
    debugPrint('[CHECKOUT] payload: $payload');
    final response = await DioClient.instance.post(
      ApiConstants.checkout,
      data: payload,
    );
    debugPrint('[CHECKOUT] response: ${response.statusCode} ${response.data}');
    final data = response.data['data'] as Map<String, dynamic>;
    return OrderModel.fromJson(data);
  }

  @override
  Future<void> sendCheckoutOtp() async {
    await DioClient.instance.post(
      ApiConstants.sendEmailOtp,
      data: {'purpose': 'checkout'},
    );
  }

  @override
  Future<List<OrderModel>> getMyOrders({int page = 1, int limit = 10}) async {
    final response = await DioClient.instance.get(
      ApiConstants.orders,
      queryParameters: {
        'page': page,
        'limit': limit,
      },
    );
    final data = response.data['data'] as List<dynamic>? ?? [];
    return data
        .map((e) => OrderModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<OrderModel> getOrderDetail(int orderId) async {
    final response =
        await DioClient.instance.get('${ApiConstants.orders}/$orderId');
    final data = response.data['data'] as Map<String, dynamic>;
    return OrderModel.fromJson(data);
  }

  @override
  Future<OrderModel> confirmPayment({
    required int orderId,
    required String status,
    String? reference,
    String? transactionId,
  }) async {
    final payload = {
      'status': status,
      'reference': reference ?? '',
      'transaction_id': transactionId ?? '',
    };
    try {
      debugPrint('[CONFIRM_PAYMENT] POST ${ApiConstants.orders}/$orderId/payment-confirm payload: $payload');
      final response = await DioClient.instance.post(
        '${ApiConstants.orders}/$orderId/payment-confirm',
        data: payload,
      );
      debugPrint('[CONFIRM_PAYMENT] response: ${response.statusCode} ${response.data}');
      final data = response.data['data'] as Map<String, dynamic>;
      return OrderModel.fromJson(data);
    } catch (e) {
      debugPrint('[CONFIRM_PAYMENT] error: $e');
      rethrow;
    }
  }
}
