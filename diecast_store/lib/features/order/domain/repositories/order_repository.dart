import '../../data/models/order_model.dart';

abstract class OrderRepository {
  Future<OrderModel> checkout({
    required String shippingAddress,
    String? notes,
    required String paymentMethod,
    required String otpCode,
    required String otpType,
  });

  Future<void> sendCheckoutOtp();
  Future<List<OrderModel>> getMyOrders({int page, int limit});
  Future<OrderModel> getOrderDetail(int orderId);
  Future<OrderModel> confirmPayment({
    required int orderId,
    required String status,
    String? reference,
    String? transactionId,
  });
}
