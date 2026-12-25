import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';

/// Controller quản lý danh sách sản phẩm yêu thích (Wishlist)
/// Lưu bền vững trên máy và tự động đồng bộ lên Supabase theo user_id khi đăng nhập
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

  Future<void> _saveLocal(Set<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _storageKey,
      ids.map((e) => e.toString()).toList(),
    );
  }

  Future<void> toggle(int productId, {bool haptic = true}) async {
    if (haptic) {
      await HapticFeedback.selectionClick();
    }
    final next = Set<int>.from(favoriteIds.value);
    final added = !next.contains(productId);
    if (added) {
      next.add(productId);
    } else {
      next.remove(productId);
    }
    favoriteIds.value = next;
    await _saveLocal(next);

    final userId = AuthSession.instance.user?.userId;
    if (userId != null) {
      await _syncItemRemote(userId: userId, productId: productId, add: added);
    }
  }

  Future<void> _syncItemRemote({
    required int userId,
    required int productId,
    required bool add,
  }) async {
    try {
      if (add) {
        await DioClient.dio.post(
          '/user_wishlists',
          queryParameters: {'on_conflict': 'user_id,product_id'},
          data: {'user_id': userId, 'product_id': productId},
          options: Options(headers: {'Prefer': 'resolution=ignore-duplicates'}),
        );
      } else {
        await DioClient.dio.delete(
          '/user_wishlists',
          queryParameters: {
            'user_id': 'eq.$userId',
            'product_id': 'eq.$productId',
          },
        );
      }
    } catch (_) {
      // Giữ trải nghiệm mượt ngay cả khi offline hoặc bảng chưa migration
    }
  }

  /// Đồng bộ 2 chiều Wishlist giữa thiết bị và Supabase khi đăng nhập / mở app
  Future<void> syncWithUser(int userId) async {
    try {
      final res = await DioClient.dio.get(
        '/user_wishlists',
        queryParameters: {
          'user_id': 'eq.$userId',
          'select': 'product_id',
        },
      );
      if (res.statusCode != 200 || res.data is! List) return;

      final remoteIds = (res.data as List)
          .map((e) => ((e as Map)['product_id'] as num?)?.toInt())
          .whereType<int>()
          .toSet();

      final localOnly = favoriteIds.value.difference(remoteIds);
      if (localOnly.isNotEmpty) {
        await DioClient.dio.post(
          '/user_wishlists',
          queryParameters: {'on_conflict': 'user_id,product_id'},
          data: localOnly
              .map((pid) => {'user_id': userId, 'product_id': pid})
              .toList(),
          options: Options(headers: {'Prefer': 'resolution=ignore-duplicates'}),
        );
      }

      final merged = {...remoteIds, ...favoriteIds.value};
      favoriteIds.value = merged;
      await _saveLocal(merged);
    } catch (_) {
      // Bỏ qua lỗi mạng khi đồng bộ nền
    }
  }

  Future<void> clear({bool syncRemote = false}) async {
    favoriteIds.value = {};
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);

    if (syncRemote) {
      final userId = AuthSession.instance.user?.userId;
      if (userId != null) {
        try {
          await DioClient.dio.delete(
            '/user_wishlists',
            queryParameters: {'user_id': 'eq.$userId'},
          );
        } catch (_) {}
      }
    }
  }
}
