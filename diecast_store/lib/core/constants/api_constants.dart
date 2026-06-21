import 'package:flutter/foundation.dart';

class ApiConstants {
  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_baseUrlOverride.isNotEmpty) {
      return _baseUrlOverride;
    }

    // Android emulator cannot reach the host machine through 127.0.0.1.
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    return 'http://$host:8082/v1';
  }

  static const String verifyToken = '/auth/verify-token';
  static const String products = '/products';
  static const String cart = '/cart';
  static const String orders = '/orders';
  static const String checkout = '/orders/checkout';
  static const String sendEmailOtp = '/otp/send-email';
  static const int connectTimeout = 15000;
  static const int receiveTimeout = 15000;
}
