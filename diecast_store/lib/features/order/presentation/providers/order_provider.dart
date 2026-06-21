import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../data/models/order_model.dart';
import '../../data/repositories/order_repository_impl.dart';
import '../../domain/repositories/order_repository.dart';

enum OrderStatus { initial, loading, success, error }

class OrderProvider extends ChangeNotifier {
  final OrderRepository _repository = OrderRepositoryImpl();

  OrderStatus _checkoutStatus = OrderStatus.initial;
  OrderStatus _ordersStatus = OrderStatus.initial;
  bool _sendingOtp = false;
  OrderModel? _lastOrder;
  List<OrderModel> _orders = [];
  String? _error;

  OrderStatus get checkoutStatus => _checkoutStatus;
  OrderStatus get ordersStatus => _ordersStatus;
  OrderModel? get lastOrder => _lastOrder;
  List<OrderModel> get orders => _orders;
  String? get error => _error;
  bool get isCheckingOut => _checkoutStatus == OrderStatus.loading;
  bool get isSendingOtp => _sendingOtp;

  Future<bool> sendCheckoutOtp() async {
    _sendingOtp = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.sendCheckoutOtp();
      _sendingOtp = false;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal mengirim OTP';
      _sendingOtp = false;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Gagal mengirim OTP';
      _sendingOtp = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> checkout({
    required String shippingAddress,
    String? notes,
    required String paymentMethod,
    required String otpCode,
    required String otpType,
  }) async {
    _checkoutStatus = OrderStatus.loading;
    _error = null;
    notifyListeners();

    try {
      _lastOrder = await _repository.checkout(
        shippingAddress: shippingAddress,
        notes: notes,
        paymentMethod: paymentMethod,
        otpCode: otpCode,
        otpType: otpType,
      );
      _checkoutStatus = OrderStatus.success;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Checkout gagal';
      _checkoutStatus = OrderStatus.error;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Checkout gagal';
      _checkoutStatus = OrderStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchMyOrders({int page = 1, int limit = 10}) async {
    _ordersStatus = OrderStatus.loading;
    _error = null;
    notifyListeners();

    try {
      _orders = await _repository.getMyOrders(page: page, limit: limit);
      _ordersStatus = OrderStatus.success;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal memuat pesanan';
      _ordersStatus = OrderStatus.error;
    } catch (_) {
      _error = 'Gagal memuat pesanan';
      _ordersStatus = OrderStatus.error;
    }

    notifyListeners();
  }

  Future<OrderModel?> fetchOrderDetail(int orderId) async {
    try {
      final order = await _repository.getOrderDetail(orderId);
      return order;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal memuat detail pesanan';
      notifyListeners();
      return null;
    } catch (_) {
      _error = 'Gagal memuat detail pesanan';
      notifyListeners();
      return null;
    }
  }

  Future<OrderModel?> confirmPayment({
    required int orderId,
    required String status,
    String? reference,
    String? transactionId,
  }) async {
    try {
      final order = await _repository.confirmPayment(
        orderId: orderId,
        status: status,
        reference: reference,
        transactionId: transactionId,
      );

      _lastOrder = order;
      final index = _orders.indexWhere((item) => item.id == order.id);
      if (index >= 0) {
        _orders[index] = order;
      }
      notifyListeners();
      return order;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal mengonfirmasi pembayaran';
      notifyListeners();
      return null;
    } catch (_) {
      _error = 'Gagal mengonfirmasi pembayaran';
      notifyListeners();
      return null;
    }
  }

  void resetCheckoutState() {
    _checkoutStatus = OrderStatus.initial;
    _error = null;
    notifyListeners();
  }

  String? _readMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      return data['message'] as String?;
    }
    return null;
  }
}
