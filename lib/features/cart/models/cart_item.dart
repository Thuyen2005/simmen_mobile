import 'package:simmen_mobile/features/catalog/models/product.dart';

/// Một dòng sản phẩm trong giỏ hàng (định danh duy nhất theo productId + size)
class CartItem {
  final Product product;
  final String size;
  final int quantity;

  const CartItem({
    required this.product,
    required this.size,
    required this.quantity,
  });

  int get lineTotal => product.price * quantity;

  CartItem copyWith({int? quantity}) {
    return CartItem(
      product: product,
      size: size,
      quantity: quantity ?? this.quantity,
    );
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      product: Product.fromJson(json['product'] as Map<String, dynamic>),
      size: json['size'] as String? ?? 'L',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'product': product.toJson(),
        'size': size,
        'quantity': quantity,
      };
}
