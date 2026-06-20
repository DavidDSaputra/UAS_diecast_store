import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../data/models/cart_model.dart';
import '../../data/repositories/cart_repository_impl.dart';
import '../../domain/repositories/cart_repository.dart';

enum CartStatus { initial, loading, loaded, error }

class CartProvider extends ChangeNotifier {
  final CartRepository _repository = CartRepositoryImpl();

  CartStatus _status = CartStatus.initial;
  CartModel? _cart;
  String? _error;
  bool _isAdding = false;
  bool _isUpdating = false;

  CartStatus get status => _status;
  CartModel? get cart => _cart;
  String? get error => _error;
  bool get isAdding => _isAdding;
  bool get isUpdating => _isUpdating;
  int get itemCount => _cart?.itemCount ?? 0;

  Future<void> fetchCart() async {
    _status = CartStatus.loading;
    _error = null;
    notifyListeners();

    try {
      _cart = await _repository.getCart();
      _status = CartStatus.loaded;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal memuat keranjang';
      _status = CartStatus.error;
    } catch (_) {
      _error = 'Gagal memuat keranjang';
      _status = CartStatus.error;
    }

    notifyListeners();
  }

  Future<bool> addToCart(int productId, int quantity) async {
    _isAdding = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.addToCart(productId, quantity);
      await fetchCart();
      return true;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal menambahkan ke keranjang';
      return false;
    } catch (_) {
      _error = 'Gagal menambahkan ke keranjang';
      return false;
    } finally {
      _isAdding = false;
      notifyListeners();
    }
  }

  Future<void> updateItem(int cartItemId, int quantity) async {
    _isUpdating = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.updateCartItem(cartItemId, quantity);
      await fetchCart();
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal memperbarui item';
      _status = CartStatus.error;
      notifyListeners();
    } catch (_) {
      _error = 'Gagal memperbarui item';
      _status = CartStatus.error;
      notifyListeners();
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<void> removeItem(int cartItemId) async {
    _isUpdating = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.removeCartItem(cartItemId);
      await fetchCart();
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal menghapus item';
      _status = CartStatus.error;
      notifyListeners();
    } catch (_) {
      _error = 'Gagal menghapus item';
      _status = CartStatus.error;
      notifyListeners();
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<void> clearCart() async {
    _isUpdating = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.clearCart();
      _cart = const CartModel(items: [], total: 0, itemCount: 0);
      _status = CartStatus.loaded;
    } on DioException catch (e) {
      _error = _readMessage(e) ?? 'Gagal mengosongkan keranjang';
      _status = CartStatus.error;
    } catch (_) {
      _error = 'Gagal mengosongkan keranjang';
      _status = CartStatus.error;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  void setCartEmpty() {
    _cart = const CartModel(items: [], total: 0, itemCount: 0);
    _status = CartStatus.loaded;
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
