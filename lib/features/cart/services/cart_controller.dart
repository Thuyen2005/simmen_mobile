import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/core/constants/brand_info.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/cart/models/cart_item.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';

/// Controller quản lý giỏ hàng theo cặp (productId + size), kiểm tra tồn kho theo size & đồng bộ Supabase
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

  int _totalQuantityForProduct(int productId) => items.value
      .where((e) => e.product.productId == productId)
      .fold<int>(0, (sum, e) => sum + e.quantity);

  int _quantityForProductSize(int productId, String size) => items.value
      .where((e) => e.product.productId == productId && e.size == size)
      .fold<int>(0, (sum, e) => sum + e.quantity);

  String? addItem(Product product, {String? size, int quantity = 1}) {
    if (!product.isInStock) {
      return 'Sản phẩm "${product.productName}" hiện đã hết hàng.';
    }
    if (quantity <= 0) return null;

    final chosenSize =
        size ?? (product.sizes.isNotEmpty ? product.sizes.first : 'L');

    if (product.sizeStocks.isNotEmpty) {
      final sizeStock = product.stockForSize(chosenSize);
      if (sizeStock <= 0) {
        return 'Size $chosenSize của "${product.productName}" hiện đã hết hàng.';
      }
      final currentForSize =
          _quantityForProductSize(product.productId, chosenSize);
      if (currentForSize + quantity > sizeStock) {
        return 'Size $chosenSize chỉ còn $sizeStock sản phẩm trong kho.';
      }
    } else {
      final currentTotal = _totalQuantityForProduct(product.productId);
      if (currentTotal + quantity > product.stock) {
        return 'Số lượng tối đa còn lại trong kho là ${product.stock}.';
      }
    }

    final current = List<CartItem>.from(items.value);
    final idx = current.indexWhere(
      (e) => e.product.productId == product.productId && e.size == chosenSize,
    );

    if (idx != -1) {
      current[idx] = current[idx].copyWith(
        quantity: current[idx].quantity + quantity,
      );
    } else {
      current.add(
        CartItem(product: product, size: chosenSize, quantity: quantity),
      );
    }
    items.value = current;
    _persist();

    final updatedItem = current.firstWhere(
      (e) => e.product.productId == product.productId && e.size == chosenSize,
    );
    _syncUpsertRemote(updatedItem);
    return null;
  }

  String? updateQuantity(int index, int delta) {
    final current = List<CartItem>.from(items.value);
    if (index < 0 || index >= current.length) return null;

    final item = current[index];
    final newQty = item.quantity + delta;
    if (newQty <= 0) {
      current.removeAt(index);
      items.value = current;
      _persist();
      _syncDeleteRemote(item.product.productId, item.size);
      return null;
    }

    if (delta > 0) {
      if (item.product.sizeStocks.isNotEmpty) {
        final sizeStock = item.product.stockForSize(item.size);
        if (newQty > sizeStock) {
          return 'Size ${item.size} chỉ còn $sizeStock sản phẩm.';
        }
      } else if (_totalQuantityForProduct(item.product.productId) + delta >
          item.product.stock) {
        return 'Kho chỉ còn ${item.product.stock} sản phẩm.';
      }
    }

    final updated = item.copyWith(quantity: newQty);
    current[index] = updated;
    items.value = current;
    _persist();
    _syncUpsertRemote(updated);
    return null;
  }

  void removeItem(int index) {
    final current = List<CartItem>.from(items.value);
    if (index >= 0 && index < current.length) {
      final removed = current.removeAt(index);
      items.value = current;
      _persist();
      _syncDeleteRemote(removed.product.productId, removed.size);
    }
  }

  void insertItem(int index, CartItem item) {
    final current = List<CartItem>.from(items.value);
    final safeIdx = index.clamp(0, current.length);
    current.insert(safeIdx, item);
    items.value = current;
    _persist();
    _syncUpsertRemote(item);
  }

  void clear({bool syncRemote = true}) {
    items.value = [];
    _persist();
    if (syncRemote) {
      _syncClearRemote();
    }
  }

  Future<void> _syncUpsertRemote(CartItem item) async {
    final userId = AuthSession.instance.user?.userId;
    if (userId == null) return;
    try {
      await DioClient.dio.post(
        '/user_cart_items',
        queryParameters: {'on_conflict': 'user_id,product_id,size'},
        data: {
          'user_id': userId,
          'product_id': item.product.productId,
          'size': item.size,
          'quantity': item.quantity,
        },
        options: Options(headers: {'Prefer': 'resolution=merge-duplicates'}),
      );
    } catch (_) {}
  }

  Future<void> _syncDeleteRemote(int productId, String size) async {
    final userId = AuthSession.instance.user?.userId;
    if (userId == null) return;
    try {
      await DioClient.dio.delete(
        '/user_cart_items',
        queryParameters: {
          'user_id': 'eq.$userId',
          'product_id': 'eq.$productId',
          'size': 'eq.$size',
        },
      );
    } catch (_) {}
  }

  Future<void> _syncClearRemote() async {
    final userId = AuthSession.instance.user?.userId;
    if (userId == null) return;
    try {
      await DioClient.dio.delete(
        '/user_cart_items',
        queryParameters: {'user_id': 'eq.$userId'},
      );
    } catch (_) {}
  }

  /// Đồng bộ giỏ hàng hai chiều giữa thiết bị và Supabase theo user_id
  Future<void> syncWithUser(int userId) async {
    try {
      final res = await DioClient.dio.get(
        '/user_cart_items',
        queryParameters: {
          'user_id': 'eq.$userId',
          'select': 'product_id,size,quantity,products(*)',
          'order': 'cart_item_id.asc',
        },
      );
      if (res.statusCode != 200 || res.data is! List) return;

      final Map<String, CartItem> mergedMap = {};
      for (final raw in res.data as List) {
        final row = raw as Map<String, dynamic>;
        final prodJson = row['products'];
        if (prodJson is! Map<String, dynamic>) continue;
        final product = Product.fromJson(prodJson);
        final size = row['size'] as String? ?? 'L';
        final qty = (row['quantity'] as num?)?.toInt() ?? 1;
        if (!product.isSizeInStock(size) || qty <= 0) continue;

        final clampedQty = qty.clamp(1, product.stockForSize(size));
        final key = '${product.productId}_$size';
        mergedMap[key] = CartItem(
          product: product,
          size: size,
          quantity: clampedQty,
        );
      }

      final List<CartItem> toPush = [];
      for (final local in items.value) {
        final key = '${local.product.productId}_${local.size}';
        final existing = mergedMap[key];
        if (existing == null) {
          final maxStock = local.product.stockForSize(local.size);
          if (maxStock > 0) {
            final safeItem = local.copyWith(
              quantity: local.quantity.clamp(1, maxStock),
            );
            mergedMap[key] = safeItem;
            toPush.add(safeItem);
          }
        }
      }

      if (toPush.isNotEmpty) {
        await DioClient.dio.post(
          '/user_cart_items',
          queryParameters: {'on_conflict': 'user_id,product_id,size'},
          data: toPush
              .map(
                (e) => {
                  'user_id': userId,
                  'product_id': e.product.productId,
                  'size': e.size,
                  'quantity': e.quantity,
                },
              )
              .toList(),
          options: Options(headers: {'Prefer': 'resolution=merge-duplicates'}),
        );
      }

      items.value = mergedMap.values.toList();
      await _persist();
    } catch (_) {}
  }
}
