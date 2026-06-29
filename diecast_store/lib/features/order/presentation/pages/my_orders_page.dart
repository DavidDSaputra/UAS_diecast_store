import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/utils/price_formatter.dart';
import '../../data/models/order_model.dart';
import '../providers/order_provider.dart';

class MyOrdersPage extends StatefulWidget {
  const MyOrdersPage({super.key});

  @override
  State<MyOrdersPage> createState() => _MyOrdersPageState();
}

class _MyOrdersPageState extends State<MyOrdersPage>
    with WidgetsBindingObserver {
  // Tracks which order IDs are currently being checked
  final Set<int> _checkingIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OrderProvider>().fetchMyOrders();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Refresh orders when navigating back to this page (e.g. after payment)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<OrderProvider>().fetchMyOrders();
    }
  }

  Future<void> _openOrderDetail(OrderModel order) async {
    final detail =
        await context.read<OrderProvider>().fetchOrderDetail(order.id);
    if (!mounted) return;

    if (detail == null) {
      final msg = context.read<OrderProvider>().error ??
          'Gagal memuat detail pesanan';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
      return;
    }

    Navigator.pushNamed(context, AppRouter.orderSuccess,
        arguments: detail);
  }

  // Polls the backend for the latest status of a single pending order
  Future<void> _checkOrderStatus(OrderModel order) async {
    if (_checkingIds.contains(order.id)) return;
    setState(() => _checkingIds.add(order.id));

    final orderProv = context.read<OrderProvider>();
    final latest = await orderProv.fetchOrderDetail(order.id);

    if (!mounted) return;
    setState(() => _checkingIds.remove(order.id));

    if (latest == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                orderProv.error ?? 'Gagal memeriksa status')),
      );
      return;
    }

    if (latest.status != order.status) {
      // Status changed — refresh the full list
      await orderProv.fetchMyOrders();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Status diperbarui: ${_statusLabel(latest.status)}')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Status belum berubah. Coba beberapa saat lagi.')),
      );
    }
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

  Color _statusColor(String status) => switch (status) {
        'pending' => const Color(0xFFE65100),
        'paid' || 'delivered' => const Color(0xFF2E7D32),
        'processing' => const Color(0xFF1565C0),
        'shipped' => const Color(0xFF6A1B9A),
        'cancelled' => AppColors.primary,
        _ => Colors.grey,
      };

  IconData _statusIcon(String status) => switch (status) {
        'pending' => Icons.hourglass_empty_rounded,
        'paid' => Icons.check_circle_outline_rounded,
        'processing' => Icons.settings_outlined,
        'shipped' => Icons.local_shipping_outlined,
        'delivered' => Icons.check_circle_rounded,
        'cancelled' => Icons.cancel_outlined,
        _ => Icons.receipt_long_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Pesanan Saya')),
      body: Consumer<OrderProvider>(
        builder: (context, orderProv, _) {
          if (orderProv.ordersStatus == OrderStatus.loading ||
              orderProv.ordersStatus == OrderStatus.initial) {
            return const Center(
                child: CircularProgressIndicator(
                    color: AppColors.primary));
          }

          if (orderProv.ordersStatus == OrderStatus.error) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        size: 52, color: AppColors.primary),
                    const SizedBox(height: 12),
                    Text(
                      orderProv.error ?? 'Gagal memuat pesanan',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () =>
                          orderProv.fetchMyOrders(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (orderProv.orders.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                      color: AppColors.chipBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      size: 48,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Belum ada pesanan',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pesanan kamu akan muncul di sini.',
                    style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 14),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => orderProv.fetchMyOrders(),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orderProv.orders.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final order = orderProv.orders[index];
                final isChecking =
                    _checkingIds.contains(order.id);
                return _OrderCard(
                  order: order,
                  statusLabel: _statusLabel(order.status),
                  statusColor: _statusColor(order.status),
                  statusIcon: _statusIcon(order.status),
                  isCheckingStatus: isChecking,
                  onTap: () => _openOrderDetail(order),
                  onCheckStatus: order.status == 'pending'
                      ? () => _checkOrderStatus(order)
                      : null,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// ─── Order card ───────────────────────────────────────────────────────────────

class _OrderCard extends StatelessWidget {
  final OrderModel order;
  final String statusLabel;
  final Color statusColor;
  final IconData statusIcon;
  final bool isCheckingStatus;
  final VoidCallback onTap;
  final VoidCallback? onCheckStatus;

  const _OrderCard({
    required this.order,
    required this.statusLabel,
    required this.statusColor,
    required this.statusIcon,
    required this.isCheckingStatus,
    required this.onTap,
    required this.onCheckStatus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: statusColor.withAlpha(20),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(statusIcon,
                        color: statusColor, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Order #${order.id}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatRupiah(order.totalAmount),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withAlpha(18),
                            borderRadius:
                                BorderRadius.circular(999),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: Colors.grey.shade400),
                ],
              ),
            ),
          ),
          // "Cek Status" row — only for pending orders
          if (onCheckStatus != null) ...[
            Divider(
                height: 1,
                color: Colors.grey.shade100),
            InkWell(
              onTap: isCheckingStatus ? null : onCheckStatus,
              borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    if (isCheckingStatus)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      )
                    else
                      const Icon(Icons.refresh_rounded,
                          size: 16,
                          color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text(
                      isCheckingStatus
                          ? 'Memeriksa status...'
                          : 'Cek Status Pembayaran',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
