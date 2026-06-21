import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

class PaymentCallbackData {
  final String status;
  final String? reference;
  final String? transactionId;
  final String? error;
  final int? orderId;

  const PaymentCallbackData({
    required this.status,
    this.reference,
    this.transactionId,
    this.error,
    this.orderId,
  });

  bool get isSuccess => status == 'success';
  bool get isFailed => status == 'failed';
  bool get isCancelled => status == 'cancelled';

  factory PaymentCallbackData.fromUri(Uri uri) {
    return PaymentCallbackData(
      status: uri.queryParameters['status'] ?? 'unknown',
      reference: uri.queryParameters['reference'],
      transactionId: uri.queryParameters['transaction_id'],
      error: uri.queryParameters['error'],
      orderId: int.tryParse(uri.queryParameters['order_id'] ?? ''),
    );
  }
}

class GlobalInstitutePayService {
  GlobalInstitutePayService._();

  static final GlobalInstitutePayService instance =
      GlobalInstitutePayService._();

  static const String merchantId = 'DIECAST_STORE';
  static const String merchantName = 'Diecast Store';
  static const String callbackScheme = 'diecaststore';
  static const String callbackHost = 'payment-callback';

  final AppLinks _appLinks = AppLinks();
  final StreamController<PaymentCallbackData> _callbackController =
      StreamController<PaymentCallbackData>.broadcast();

  StreamSubscription<Uri>? _linkSubscription;
  PaymentCallbackData? _pendingCallback;
  bool _initialized = false;

  Stream<PaymentCallbackData> get onCallback => _callbackController.stream;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    _linkSubscription = _appLinks.uriLinkStream.listen(
      _handleUri,
      onError: (error) => debugPrint('[GlobalPay] Deeplink error: $error'),
    );

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handleUri(initialUri);
      }
    } catch (error) {
      debugPrint('[GlobalPay] Initial deeplink error: $error');
    }
  }

  Future<bool> openPayment({
    required int orderId,
    required double amount,
    required String description,
    String? reference,
  }) async {
    final uri = buildPaymentUri(
      orderId: orderId,
      amount: amount,
      description: description,
      reference: reference,
    );

    try {
      return launchUrl(uri, mode: LaunchMode.externalNonBrowserApplication);
    } catch (error) {
      debugPrint('[GlobalPay] Tidak bisa membuka Dompet Kampus: $error');
      return false;
    }
  }

  Uri buildPaymentUri({
    required int orderId,
    required double amount,
    required String description,
    String? reference,
  }) {
    return Uri(
      scheme: 'dompetkampus',
      host: 'pay',
      queryParameters: {
        'merchant_id': merchantId,
        'merchant_name': merchantName,
        'amount': amount.toStringAsFixed(0),
        'description': description,
        'reference':
            reference?.isNotEmpty == true ? reference! : 'INV-$orderId',
        'callback': Uri(
          scheme: callbackScheme,
          host: callbackHost,
          queryParameters: {'order_id': '$orderId'},
        ).toString(),
      },
    );
  }

  PaymentCallbackData? consumePendingCallback() {
    final callback = _pendingCallback;
    _pendingCallback = null;
    return callback;
  }

  void dispose() {
    _linkSubscription?.cancel();
    _callbackController.close();
  }

  void _handleUri(Uri uri) {
    if (uri.scheme != callbackScheme || uri.host != callbackHost) {
      return;
    }

    final callback = PaymentCallbackData.fromUri(uri);
    _pendingCallback = callback;
    _callbackController.add(callback);
    debugPrint(
      '[GlobalPay] Callback diterima: ${callback.status} ${callback.reference ?? ''}',
    );
  }
}
