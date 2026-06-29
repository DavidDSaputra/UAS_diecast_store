class ApiConstants {
  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static const String _physicalDeviceBaseUrl = 'http://192.168.110.79:8082/v1';

  static String get baseUrl {
    if (_baseUrlOverride.isNotEmpty) {
      return _baseUrlOverride;
    }

    return _physicalDeviceBaseUrl;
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
