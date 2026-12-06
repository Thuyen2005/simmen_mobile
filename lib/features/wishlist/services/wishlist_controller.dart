import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controller quản lý danh sách sản phẩm yêu thích (Wishlist) lưu bền vững trên máy
class WishlistController {
  static final WishlistController instance = WishlistController._();
  WishlistController._();

  static const String _storageKey = 'simmen_wishlist_ids';

  final ValueNotifier<Set<int>> favoriteIds = ValueNotifier<Set<int>>({});

  int get count => favoriteIds.value.length;

  bool isFavorite(int productId) => favoriteIds.value.contains(productId);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_storageKey) ?? [];
    favoriteIds.value = saved
        .map((e) => int.tryParse(e))
        .whereType<int>()
        .toSet();
  }

  Future<void> toggle(int productId, {bool haptic = true}) async {
    if (haptic) {
      await HapticFeedback.selectionClick();
    }
    final next = Set<int>.from(favoriteIds.value);
    if (next.contains(productId)) {
      next.remove(productId);
    } else {
      next.add(productId);
    }
    favoriteIds.value = next;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _storageKey,
      next.map((e) => e.toString()).toList(),
    );
  }

  Future<void> clear() async {
    favoriteIds.value = {};
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
