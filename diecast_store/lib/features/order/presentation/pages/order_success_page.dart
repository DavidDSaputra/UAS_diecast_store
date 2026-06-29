import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/services/global_institute_pay_service.dart';
import '../../../../core/utils/price_formatter.dart';
import '../../data/models/order_model.dart';
import '../providers/order_provider.dart';

enum PaymentCheckStatus { idle, checking, success }

class OrderSuccessPage extends StatefulWidget {
  final OrderModel order;
  final bool launchPayment;

  const OrderSuccessPage({
    super.key,
    required this.order,
    this.launchPayment = false,
  });

  @override
  State<OrderSuccessPage> createState() =>
      _OrderSuccessPageState();
}

class _OrderSuccessPageState extends State<OrderSuccessPage>
    with WidgetsBindingObserver {
  PaymentCheckStatus _payStatus = PaymentCheckStatus.idle;
  bool _payLaunched = false;
  StreamSubscription<PaymentCallbackData>? _callbackSub;
  OrderModel? _confirmedOrder;
  // Saves the last received callback data so _checkStatus can retry confirmPayment
  PaymentCallbackData? _lastCallbackData;

  bool get _isGlobalInstitutePay =>
      (_confirmedOrder ?? widget.order).paymentMethod ==
      'global_institute_pay';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (_isGlobalInstitutePay && widget.launchPayment) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openGlobalInstitutePay();
      });
    }

    final pending =
        GlobalInstitutePayService.instance.consumePendingCallback();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handlePaymentCallback(pending);
      });
    }

    _callbackSub = GlobalInstitutePayService.instance.onCallback
        .listen(_handlePaymentCallback);
  }

  @override
  void dispose() {
    _callbackSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _payLaunched) {
      // Beri waktu 2 detik agar server-to-server webhook sempat memperbarui DB
      // sebelum kita query status pesanan.
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        // Coba pending callback dulu kalau stream belum memprosesnya
        final pending =
            GlobalInstitutePayService.instance.consumePendingCallback();
        if (pending != null && _lastCallbackData == null) {
          _handlePaymentCallback(pending);
        } else {
          _checkStatus();
        }
      });
    }
  }

  Future<void> _checkStatus() async {
    setState(() => _payStatus = PaymentCheckStatus.checking);
    final orderProv = context.read<OrderProvider>();
    final order = _confirmedOrder ?? widget.order;

    // If we have a saved success callback, retry confirmPayment first
    final cb = _lastCallbackData;
    if (cb != null && cb.isSuccess) {
      final confirmed = await orderProv.confirmPayment(
        orderId: order.id,
        status: cb.status,
        reference: cb.reference,
        transactionId: cb.transactionId,
      );
      if (!mounted) return;
      if (confirmed != null && confirmed.status != 'pending') {
        setState(() {
          _confirmedOrder = confirmed;
          _payStatus = PaymentCheckStatus.success;
          _lastCallbackData = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Pembayaran dikonfirmasi: ${_statusLabel(confirmed.status)}')),
        );
        return;
      }
    }

    // Fall back to polling the order detail
    final latest = await orderProv.fetchOrderDetail(order.id);
    if (!mounted) return;

    if (latest != null && latest.status != 'pending') {
      setState(() {
        _confirmedOrder = latest;
        _payStatus = PaymentCheckStatus.success;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Status pembayaran: ${_statusLabel(latest.status)}')),
      );
      return;
    }

    if (_payStatus != PaymentCheckStatus.success) {
      setState(() => _payStatus = PaymentCheckStatus.idle);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text(
              'Pembayaran belum terkonfirmasi. Coba beberapa saat lagi.')),
    );
  }

  Future<void> _openGlobalInstitutePay() async {
    final opened =
        await GlobalInstitutePayService.instance.openPayment(
      orderId: widget.order.id,
      amount: widget.order.totalAmount,
      description: widget.order.notes.isEmpty
          ? 'Order #${widget.order.id}'
          : widget.order.notes,
      reference: widget.order.paymentReference,
    );
    if (!mounted) return;

    if (opened) {
      setState(() => _payLaunched = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Selesaikan pembayaran di Dompet Kampus, lalu kembali ke aplikasi'),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content:
              Text('Aplikasi Dompet Kampus tidak ditemukan')),
    );
  }

  Future<void> _handlePaymentCallback(
      PaymentCallbackData data) async {
    if (!_isGlobalInstitutePay || !mounted) return;

    final order = _confirmedOrder ?? widget.order;
    if (data.orderId != null && data.orderId != order.id) {
      return;
    }

    final reference = data.reference;
    if (reference != null &&
        reference.isNotEmpty &&
        reference != order.paymentReference &&
        reference != 'INV-${order.id}') {
      return;
    }

    if (data.isSuccess) {
      // Always save callback data so _checkStatus can retry if this call fails
      _lastCallbackData = data;

      final confirmed =
          await context.read<OrderProvider>().confirmPayment(
            orderId: order.id,
            status: data.isSuccess ? 'paid' : data.status,
            reference: data.reference,
            transactionId: data.transactionId,
          );
      if (!mounted) return;

      if (confirmed != null) {
        setState(() {
          _confirmedOrder = confirmed;
          _payStatus = PaymentCheckStatus.success;
          _lastCallbackData = null; // cleared — no retry needed
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              data.transactionId == null
                  ? 'Pembayaran Dompet Kampus berhasil'
                  : 'Pembayaran berhasil: ${data.transactionId}',
            ),
          ),
        );
      } else {
        // confirmPayment failed — keep callback data for retry via _checkStatus
        setState(() => _payStatus = PaymentCheckStatus.idle);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Pembayaran diterima, tapi konfirmasi ke server gagal. Tekan "Cek Status" untuk mencoba ulang.'),
          ),
        );
      }
      return;
    }

    setState(() => _payStatus = PaymentCheckStatus.idle);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(data.isCancelled
            ? 'Pembayaran dibatalkan'
            : 'Pembayaran gagal: ${data.error ?? data.status}'),
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
        'pending' => 'Menunggu Pembayaran',
        'paid' => 'Pembayaran Berhasil',
        'processing' => 'Sedang Diproses',
        'shipped' => 'Dikirim',
        'delivered' => 'Diterima',
        'cancelled' => 'Dibatalkan',
        _ => status,
      };

  String _paymentLabel(String method) => switch (method) {
        'global_institute_pay' => 'Global Institute Pay',
        'bank_transfer' => 'Transfer Bank',
        'virtual_account' => 'Virtual Account',
        _ => method,
      };

  @override
  Widget build(BuildContext context) {
    final order = _confirmedOrder ?? widget.order;
    final isGlobalPay =
        order.paymentMethod == 'global_institute_pay';
    final isVa = order.paymentMethod == 'virtual_account';
    final isPaid = order.status != 'pending' &&
        order.status != 'cancelled';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail Pesanan'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Hero success card
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(8),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: isPaid
                        ? const Color(0xFFE8F5E9)
                        : AppColors.chipBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPaid
                        ? Icons.check_circle_rounded
                        : Icons.receipt_long_rounded,
                    size: 48,
                    color: isPaid
                        ? const Color(0xFF2E7D32)
                        : AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isPaid
                      ? 'Pembayaran Berhasil!'
                      : 'Pesanan Berhasil Dibuat',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Order #${order.id}',
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Order info card
          _InfoCard(
            title: 'Informasi Pesanan',
            icon: Icons.info_outline_rounded,
            child: Column(
              children: [
                _InfoRow(
                    label: 'Status',
                    value: _statusLabel(order.status)),
                _InfoRow(
                    label: 'Pembayaran',
                    value: _paymentLabel(order.paymentMethod)),
                _InfoRow(
                    label: 'Total',
                    value: formatRupiah(order.totalAmount)),
                _InfoRow(
                    label: 'Alamat',
                    value: order.shippingAddress),
                if (order.notes.isNotEmpty)
                  _InfoRow(
                      label: 'Catatan',
                      value: order.notes),
                if (order.paymentTransactionId.isNotEmpty)
                  _InfoRow(
                    label: 'Transaksi',
                    value: order.paymentTransactionId,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Payment section
          if (isGlobalPay)
            _GlobalInstitutePaySection(
              order: order,
              payStatus: _payStatus,
              payLaunched: _payLaunched,
              onOpenApp: _openGlobalInstitutePay,
              onCheckStatus: _checkStatus,
            )
          else
            _TransferSection(
              order: order,
              isVirtualAccount: isVa,
              payStatus: _payStatus,
              onCheckStatus: _checkStatus,
            ),
          const SizedBox(height: 14),
          // Order items
          _InfoCard(
            title: 'Item Pesanan',
            icon: Icons.shopping_bag_outlined,
            child: Column(
              children: order.items
                  .map(
                    (item) => Padding(
                      padding:
                          const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.productName,
                                  style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w600,
                                    fontSize: 13,
                                    color:
                                        AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.quantity} × ${formatRupiah(item.price)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        Colors.grey.shade500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatRupiah(item.subtotal),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 20),
          // Action buttons
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.pushNamed(context, AppRouter.myOrders),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Lihat Semua Pesanan'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () =>
                Navigator.pushNamedAndRemoveUntil(
              context,
              AppRouter.dashboard,
              (route) => false,
            ),
            icon: const Icon(Icons.home_rounded),
            label: const Text('Kembali ke Beranda'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ─── Transfer section ─────────────────────────────────────────────────────────

class _TransferSection extends StatelessWidget {
  final OrderModel order;
  final bool isVirtualAccount;
  final PaymentCheckStatus payStatus;
  final VoidCallback onCheckStatus;

  const _TransferSection({
    required this.order,
    required this.isVirtualAccount,
    required this.payStatus,
    required this.onCheckStatus,
  });

  @override
  Widget build(BuildContext context) {
    final reference =
        order.paymentReference.isEmpty ? '-' : order.paymentReference;
    return _InfoCard(
      title: isVirtualAccount
          ? 'Nomor Virtual Account'
          : 'Kode Referensi Transfer',
      icon: isVirtualAccount
          ? Icons.credit_card_outlined
          : Icons.account_balance_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppColors.divider),
            ),
            child: SelectableText(
              reference,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isVirtualAccount
                ? 'Gunakan nomor di atas saat membayar melalui ATM atau mobile banking.'
                : 'Sertakan kode referensi ini saat melakukan transfer bank.',
            style: TextStyle(
                color: Colors.grey.shade600, fontSize: 13),
          ),
          const SizedBox(height: 16),
          _CheckStatusButton(
              payStatus: payStatus,
              onPressed: onCheckStatus),
        ],
      ),
    );
  }
}

// ─── Global Institute Pay section ─────────────────────────────────────────────

class _GlobalInstitutePaySection extends StatelessWidget {
  final OrderModel order;
  final PaymentCheckStatus payStatus;
  final bool payLaunched;
  final VoidCallback onOpenApp;
  final VoidCallback onCheckStatus;

  const _GlobalInstitutePaySection({
    required this.order,
    required this.payStatus,
    required this.payLaunched,
    required this.onOpenApp,
    required this.onCheckStatus,
  });

  @override
  Widget build(BuildContext context) {
    return _InfoCard(
      title: 'Instruksi Dompet Kampus',
      icon: Icons.account_balance_wallet_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _InstructionRow(
              number: '1',
              text: 'Buka aplikasi Dompet Kampus dan login.'),
          _InstructionRow(
              number: '2',
              text:
                  'Selesaikan pembayaran sebesar ${formatRupiah(order.totalAmount)}.'),
          const _InstructionRow(
              number: '3',
              text:
                  'Konfirmasi dengan PIN dan OTP, lalu kembali ke sini.'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onOpenApp,
              icon:
                  const Icon(Icons.open_in_new_rounded),
              label: Text(payLaunched
                  ? 'Buka Kembali Dompet Kampus'
                  : 'Buka Dompet Kampus'),
            ),
          ),
          const SizedBox(height: 10),
          _CheckStatusButton(
              payStatus: payStatus,
              onPressed: onCheckStatus),
        ],
      ),
    );
  }
}

class _InstructionRow extends StatelessWidget {
  final String number;
  final String text;

  const _InstructionRow(
      {required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              color: AppColors.chipBg,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              number,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Reusable components ──────────────────────────────────────────────────────

class _InfoCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _InfoCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 13),
            ),
          ),
          const Text(': ',
              style: TextStyle(
                  color: Colors.grey, fontSize: 13)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckStatusButton extends StatelessWidget {
  final PaymentCheckStatus payStatus;
  final VoidCallback onPressed;

  const _CheckStatusButton({
    required this.payStatus,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final checking =
        payStatus == PaymentCheckStatus.checking;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: checking ? null : onPressed,
        icon: checking
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
            : const Icon(Icons.refresh_rounded),
        label: Text(checking
            ? 'Memeriksa Status...'
            : 'Cek Status Pembayaran'),
      ),
    );
  }
}
