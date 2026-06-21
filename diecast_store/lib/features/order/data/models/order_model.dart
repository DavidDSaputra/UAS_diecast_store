class OrderItemModel {
  final int productId;
  final String productName;
  final double price;
  final int quantity;
  final double subtotal;

  const OrderItemModel({
    required this.productId,
    required this.productName,
    required this.price,
    required this.quantity,
    required this.subtotal,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) => OrderItemModel(
        productId: json['product_id'] as int? ?? 0,
        productName: json['product_name'] as String? ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        quantity: json['quantity'] as int? ?? 0,
        subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      );
}

class OrderModel {
  final int id;
  final double totalAmount;
  final String status;
  final String shippingAddress;
  final String notes;
  final String paymentMethod;
  final String paymentReference;
  final String paymentTransactionId;
  final List<OrderItemModel> items;
  final String createdAt;

  const OrderModel({
    required this.id,
    required this.totalAmount,
    required this.status,
    required this.shippingAddress,
    required this.notes,
    required this.paymentMethod,
    required this.paymentReference,
    required this.paymentTransactionId,
    required this.items,
    required this.createdAt,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) => OrderModel(
        id: json['id'] as int? ?? json['ID'] as int? ?? 0,
        totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
        status: json['status'] as String? ?? 'pending',
        shippingAddress: json['shipping_address'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        paymentMethod: json['payment_method'] as String? ?? '',
        paymentReference: json['payment_reference'] as String? ?? '',
        paymentTransactionId: json['payment_transaction_id'] as String? ?? '',
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAt: json['created_at'] as String? ?? '',
      );
}
