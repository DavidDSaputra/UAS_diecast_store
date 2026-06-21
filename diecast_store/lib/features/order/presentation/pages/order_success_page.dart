import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/routes/app_router.dart';
import '../../../../core/services/global_institute_pay_service.dart';
import '../../../../core/utils/price_formatter.dart';
import '../../data/models/order_model.dart';
import '../providers/order_provider.dart';

enum PaymentCheckStatus { idle, checking, success }

class OrderSuccessPage extends StatefulWidget {
  final OrderModel order;

  const OrderSuccessPage({super.key, required this.order});

  @override
  State<OrderSuccessPage> createState() => _OrderSuccessPageState();
}

class _OrderSuccessPageState extends State<OrderSuccessPage>
    with WidgetsBindingObserver {
  PaymentCheckStatus _payStatus = PaymentCheckStatus.idle;
  bool _payLaunched = false;
  StreamSubscription<PaymentCallbackData>? _callbackSub;
  OrderModel? _confirmedOrder;

  bool get _isGlobalInstitutePay =>
      (_confirmedOrder ?? widget.order).paymentMethod == 'global_institute_pay';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (_isGlobalInstitutePay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openGlobalInstitutePay();
        }
      });
    }

    final pendingCallback =
        GlobalInstitutePayService.instance.consumePendingCallback();
    if (pendingCallback != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _handlePaymentCallback(pendingCallback);
        }
      });
    }

    _callbackSub = GlobalInstitutePayService.instance.onCallback.listen(
      _handlePaymentCallback,
    );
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
      _checkStatus();
    }
  }

  Future<void> _checkStatus() async {
    setState(() => _payStatus = PaymentCheckStatus.checking);
    final order = _confirmedOrder ?? widget.order;
    final latest =
        await context.read<OrderProvider>().fetchOrderDetail(order.id);
    if (!mounted) {
      return;
    }

    if (latest != null && latest.status != 'pending') {
      setState(() {
        _confirmedOrder = latest;
        _payStatus = PaymentCheckStatus.success;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Status pembayaran: ${_statusLabel(latest.status)}')),
      );
      return;
    }

    if (_payStatus != PaymentCheckStatus.success) {
      setState(() => _payStatus = PaymentCheckStatus.idle);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Belum ada perubahan status pembayaran')),
    );
  }

  Future<void> _openGlobalInstitutePay() async {
    final opened = await GlobalInstitutePayService.instance.openPayment(
      orderId: widget.order.id,
      amount: widget.order.totalAmount,
      description: widget.order.notes.isEmpty
          ? 'Order #${widget.order.id}'
          : widget.order.notes,
      reference: widget.order.paymentReference,
    );
    if (!mounted) {
      return;
    }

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
        content: Text('Aplikasi Dompet Kampus tidak ditemukan'),
      ),
    );
  }

  Future<void> _handlePaymentCallback(PaymentCallbackData data) async {
    if (!_isGlobalInstitutePay || !mounted) {
      return;
    }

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
      final confirmed = await context.read<OrderProvider>().confirmPayment(
            orderId: order.id,
            status: data.status,
            reference: data.reference,
            transactionId: data.transactionId,
          );
      if (!mounted) {
        return;
      }

      setState(() {
        _confirmedOrder = confirmed ?? order;
        _payStatus = PaymentCheckStatus.success;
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

  String _statusLabel(String status) {
    return switch (status) {
      'pending' => 'Menunggu Pembayaran',
      'paid' => 'Pembayaran Berhasil',
      'processing' => 'Sedang Diproses',
      'shipped' => 'Dikirim',
      'delivered' => 'Diterima',
      'cancelled' => 'Dibatalkan',
      _ => status,
    };
  }

  @override
  Widget build(BuildContext context) {
    final order = _confirmedOrder ?? widget.order;
    final isGlobalInstitutePay = order.paymentMethod == 'global_institute_pay';
    final isVa = order.paymentMethod == 'virtual_account';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pesanan Berhasil'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            width: 88,
            height: 88,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.green.withAlpha(25),
              shape: BoxShape.circle,
            ),
            child:
                const Icon(Icons.check_circle, size: 52, color: Colors.green),
          ),
          const Text(
            'Pesanan berhasil dibuat',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Order #${order.id} sedang menunggu proses pembayaran.',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 20),
          _InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(label: 'Status', value: _statusLabel(order.status)),
                _InfoRow(
                    label: 'Metode Bayar',
                    value: _paymentLabel(order.paymentMethod)),
                _InfoRow(
                    label: 'Total', value: formatRupiah(order.totalAmount)),
                _InfoRow(label: 'Alamat', value: order.shippingAddress),
                if (order.notes.isNotEmpty)
                  _InfoRow(label: 'Catatan', value: order.notes),
                if (order.paymentTransactionId.isNotEmpty)
                  _InfoRow(
                    label: 'Transaksi',
                    value: order.paymentTransactionId,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (isGlobalInstitutePay)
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
          const SizedBox(height: 20),
          Text(
            'Item Pesanan',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ...order.items.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(item.productName),
                subtitle:
                    Text('${item.quantity} x ${formatRupiah(item.price)}'),
                trailing: Text(
                  formatRupiah(item.subtotal),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton(
            onPressed: () => Navigator.pushNamed(context, AppRouter.myOrders),
            child: const Text('Lihat Pesanan Saya'),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context,
              AppRouter.dashboard,
              (route) => false,
            ),
            child: const Text('Kembali ke Dashboard'),
          ),
        ],
      ),
    );
  }

  String _paymentLabel(String method) {
    return switch (method) {
      'global_institute_pay' => 'Global Institute Pay',
      'bank_transfer' => 'Transfer Bank',
      'virtual_account' => 'Virtual Account',
      _ => method,
    };
  }
}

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isVirtualAccount
                ? 'Nomor Virtual Account'
                : 'Kode Referensi Transfer',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          SelectableText(
            reference,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.1),
          ),
          const SizedBox(height: 10),
          Text(
            isVirtualAccount
                ? 'Gunakan nomor di atas saat membayar melalui ATM atau mobile banking.'
                : 'Sertakan kode referensi ini saat melakukan transfer bank.',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
          _CheckStatusButton(
            payStatus: payStatus,
            onPressed: onCheckStatus,
          ),
        ],
      ),
    );
  }
}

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Instruksi Dompet Kampus',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          const Text('1. Buka aplikasi Dompet Kampus dan login.'),
          Text(
              '2. Selesaikan pembayaran sebesar ${formatRupiah(order.totalAmount)}.'),
          const Text('3. Konfirmasi dengan PIN dan OTP, lalu kembali ke sini.'),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onOpenApp,
            icon: const Icon(Icons.open_in_new),
            label: Text(payLaunched
                ? 'Buka Kembali Dompet Kampus'
                : 'Buka Dompet Kampus'),
          ),
          const SizedBox(height: 10),
          _CheckStatusButton(
            payStatus: payStatus,
            onPressed: onCheckStatus,
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final Widget child;

  const _InfoCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ),
          const Text(': '),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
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
    final checking = payStatus == PaymentCheckStatus.checking;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: checking ? null : onPressed,
        icon: checking
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded),
        label: Text(checking ? 'Memeriksa Status...' : 'Cek Status Pembayaran'),
      ),
    );
  }
}
