/// Chi tiết một dòng sản phẩm trong đơn hàng (từ view_order_details)
class OrderDetailItem {
  final int detailId;
  final int orderId;
  final int productId;
  final String productName;
  final String image;
  final String size;
  final int quantity;
  final int unitPrice;
  final int subTotal;

  const OrderDetailItem({
    required this.detailId,
    required this.orderId,
    required this.productId,
    required this.productName,
    required this.image,
    required this.size,
    required this.quantity,
    required this.unitPrice,
    required this.subTotal,
  });

  factory OrderDetailItem.fromJson(Map<String, dynamic> json) {
    final qty = (json['quantity'] as num?)?.toInt() ?? 1;
    final price = (json['unit_price'] as num?)?.toInt() ?? 0;
    return OrderDetailItem(
      detailId: (json['detail_id'] as num?)?.toInt() ?? 0,
      orderId: (json['order_id'] as num?)?.toInt() ?? 0,
      productId: (json['product_id'] as num?)?.toInt() ?? 0,
      productName: json['product_name'] as String? ?? '',
      image: json['image'] as String? ?? 'assets/images/products/default.jpg',
      size: json['size'] as String? ?? 'L',
      quantity: qty,
      unitPrice: price,
      subTotal: (json['sub_total'] as num?)?.toInt() ?? (qty * price),
    );
  }
}

/// Model đơn hàng SIMMEN (khớp public.orders & view_order_details)
class OrderModel {
  final int orderId;
  final int userId;
  final DateTime orderDate;
  final String receiverName;
  final String receiverPhone;
  final String shippingAddress;
  final String note;
  final int totalAmount;
  final int shippingFee;
  final String paymentMethod;
  final int status; // 0: Đơn mới, 1: Đang giao, 2: Hoàn thành, 3: Đã huỷ
  final List<OrderDetailItem> items;

  const OrderModel({
    required this.orderId,
    required this.userId,
    required this.orderDate,
    required this.receiverName,
    required this.receiverPhone,
    required this.shippingAddress,
    this.note = '',
    required this.totalAmount,
    this.shippingFee = 0,
    this.paymentMethod = 'COD',
    required this.status,
    required this.items,
  });

  bool get canCancel => status == 0;

  String get statusLabel {
    switch (status) {
      case 0:
        return 'Đơn mới';
      case 1:
        return 'Đang giao';
      case 2:
        return 'Hoàn thành';
      case 3:
        return 'Đã huỷ';
      default:
        return 'Không xác định';
    }
  }

  String get paymentMethodLabel => paymentMethod == 'BANK_TRANSFER'
      ? 'Chuyển khoản ngân hàng'
      : 'Thanh toán khi nhận hàng (COD)';

  int get totalQuantity =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  static List<OrderModel> groupFromViewRows(List<dynamic> rows) {
    final Map<int, List<Map<String, dynamic>>> grouped = {};
    final List<int> orderIdsInOrder = [];

    for (final raw in rows) {
      final row = raw as Map<String, dynamic>;
      final oid = (row['order_id'] as num?)?.toInt() ?? 0;
      if (!grouped.containsKey(oid)) {
        grouped[oid] = [];
        orderIdsInOrder.add(oid);
      }
      grouped[oid]!.add(row);
    }

    return orderIdsInOrder.map((oid) {
      final list = grouped[oid]!;
      final first = list.first;
      return OrderModel(
        orderId: oid,
        userId: (first['user_id'] as num?)?.toInt() ?? 0,
        orderDate: DateTime.tryParse(first['order_date']?.toString() ?? '') ??
            DateTime.now(),
        receiverName: first['receiver_name'] as String? ?? '',
        receiverPhone: first['receiver_phone'] as String? ?? '',
        shippingAddress: first['shipping_address'] as String? ?? '',
        note: first['note'] as String? ?? '',
        totalAmount: (first['total_amount'] as num?)?.toInt() ?? 0,
        shippingFee: (first['shipping_fee'] as num?)?.toInt() ?? 0,
        paymentMethod: first['payment_method'] as String? ?? 'COD',
        status: (first['status'] as num?)?.toInt() ?? 0,
        items: list.map((e) => OrderDetailItem.fromJson(e)).toList(),
      );
    }).toList();
  }
}
