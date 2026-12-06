import 'dart:convert';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/core/constants/brand_info.dart';
import 'package:simmen_mobile/features/cart/models/cart_item.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';

/// Controller quản lý giỏ hàng theo cặp (productId + size) & tính Freeship
class CartController {
  static final CartController instance = CartController._();
  CartController._();

  static const _cartKey = 'simmen_cart_items';

  final ValueNotifier<List<CartItem>> items = ValueNotifier<List<CartItem>>([]);

  int get totalCount =>
      items.value.fold<int>(0, (sum, item) => sum + item.quantity);

  int get subtotal =>
      items.value.fold<int>(0, (sum, item) => sum + item.lineTotal);

  int get shippingFee {
    if (subtotal == 0 || subtotal >= BrandInfo.freeShippingThreshold) return 0;
    return BrandInfo.standardShippingFee;
  }

  int get total => subtotal + shippingFee;

  int get remainingForFreeShipping {
    if (subtotal >= BrandInfo.freeShippingThreshold) return 0;
    return BrandInfo.freeShippingThreshold - subtotal;
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cartKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        items.value = decoded
            .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        await prefs.remove(_cartKey);
      }
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cartKey,
      jsonEncode(items.value.map((e) => e.toJson()).toList()),
    );
  }

  String? addItem(Product product, {String? size, int quantity = 1}) {
    if (!product.isInStock) {
      return 'Sản phẩm "${product.productName}" hiện đã hết hàng.';
    }
    final chosenSize =
        size ?? (product.sizes.isNotEmpty ? product.sizes.first : 'L');
    final current = List<CartItem>.from(items.value);
    final idx = current.indexWhere(
      (e) => e.product.productId == product.productId && e.size == chosenSize,
    );

    if (idx != -1) {
      final newQty = current[idx].quantity + quantity;
      if (newQty > product.stock) {
        return 'Số lượng tối đa còn lại trong kho là ${product.stock}.';
      }
      current[idx] = current[idx].copyWith(quantity: newQty);
    } else {
      final safeQty = quantity > product.stock ? product.stock : quantity;
      current.add(
        CartItem(product: product, size: chosenSize, quantity: safeQty),
      );
    }
    items.value = current;
    _persist();
    return null;
  }

  String? updateQuantity(int index, int delta) {
    final current = List<CartItem>.from(items.value);
    if (index < 0 || index >= current.length) return null;

    final item = current[index];
    final newQty = item.quantity + delta;
    if (newQty <= 0) {
      current.removeAt(index);
    } else if (newQty > item.product.stock) {
      return 'Kho chỉ còn ${item.product.stock} sản phẩm.';
    } else {
      current[index] = item.copyWith(quantity: newQty);
    }
    items.value = current;
    _persist();
    return null;
  }

  void removeItem(int index) {
    final current = List<CartItem>.from(items.value);
    if (index >= 0 && index < current.length) {
      current.removeAt(index);
      items.value = current;
      _persist();
    }
  }

  void insertItem(int index, CartItem item) {
    final current = List<CartItem>.from(items.value);
    final safeIdx = index.clamp(0, current.length);
    current.insert(safeIdx, item);
    items.value = current;
    _persist();
  }

  void clear() {
    items.value = [];
    _persist();
  }
}
