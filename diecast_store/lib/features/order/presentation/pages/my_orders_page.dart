import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/routes/app_router.dart';
import '../../../../core/utils/price_formatter.dart';
import '../../data/models/order_model.dart';
import '../providers/order_provider.dart';

class MyOrdersPage extends StatefulWidget {
  const MyOrdersPage({super.key});

  @override
  State<MyOrdersPage> createState() => _MyOrdersPageState();
}

class _MyOrdersPageState extends State<MyOrdersPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OrderProvider>().fetchMyOrders();
    });
  }

  Future<void> _openOrderDetail(BuildContext context, OrderModel order) async {
    final detail =
        await context.read<OrderProvider>().fetchOrderDetail(order.id);
    if (!context.mounted) {
      return;
    }

    if (detail == null) {
      final message =
          context.read<OrderProvider>().error ?? 'Gagal memuat detail pesanan';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    Navigator.pushNamed(
      context,
      AppRouter.orderSuccess,
      arguments: detail,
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

  Color _statusColor(String status) {
    return switch (status) {
      'pending' => Colors.orange,
      'paid' => Colors.green,
      'processing' => Colors.blue,
      'shipped' => Colors.purple,
      'delivered' => Colors.green,
      'cancelled' => Colors.red,
      _ => Colors.grey,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pesanan Saya')),
      body: Consumer<OrderProvider>(
        builder: (context, orderProv, _) {
          if (orderProv.ordersStatus == OrderStatus.loading ||
              orderProv.ordersStatus == OrderStatus.initial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (orderProv.ordersStatus == OrderStatus.error) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(orderProv.error ?? 'Gagal memuat pesanan'),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => orderProv.fetchMyOrders(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            );
          }

          if (orderProv.orders.isEmpty) {
            return const Center(
              child: Text('Belum ada pesanan'),
            );
          }

          return RefreshIndicator(
            onRefresh: () => orderProv.fetchMyOrders(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: orderProv.orders.length,
              itemBuilder: (context, index) {
                final order = orderProv.orders[index];
                final statusColor = _statusColor(order.status);

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    onTap: () => _openOrderDetail(context, order),
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(
                      'Order #${order.id}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(formatRupiah(order.totalAmount)),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(20),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _statusLabel(order.status),
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
