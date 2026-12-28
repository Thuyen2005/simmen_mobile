import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';

/// Repository truy vấn Danh mục & Sản phẩm kèm bộ nhớ đệm nhẹ (cache)
class CatalogRepository {
  CatalogRepository._();

  static List<Category>? _cachedCategories;
  static List<Product>? _cachedAllProducts;
  static String? lastError;
  static final ValueNotifier<int> catalogRevision = ValueNotifier<int>(0);

  /// Xóa cache khi có thay đổi tồn kho (đặt/hủy đơn hoặc người dùng kéo làm mới)
  static void invalidateProductsCache({bool notify = true}) {
    _cachedAllProducts = null;
    if (notify) catalogRevision.value++;
  }

  /// Xóa cache danh mục khi Admin thêm/sửa/xoá danh mục
  static void invalidateCategoriesCache({bool notify = true}) {
    _cachedCategories = null;
    if (notify) catalogRevision.value++;
  }

  static Future<List<Category>> getCategories({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _cachedCategories != null &&
        _cachedCategories!.isNotEmpty) {
      return _cachedCategories!;
    }
    try {
      final res = await DioClient.dio.get(
        '/categories',
        queryParameters: {
          'select': '*',
          'order': 'category_id.asc',
        },
      );
      if (res.statusCode == 200 && res.data is List) {
        _cachedCategories = (res.data as List)
            .map((e) => Category.fromJson(e as Map<String, dynamic>))
            .toList();
        return _cachedCategories!;
      }
      return _cachedCategories ?? [];
    } catch (_) {
      return _cachedCategories ?? [];
    }
  }

  static Future<List<Product>> getProducts({
    int? categoryId,
    String? groupType,
    bool onlyNew = false,
    bool onlySale = false,
    String? search,
    bool forceRefresh = false,
  }) async {
    final isUnfiltered = categoryId == null &&
        (groupType == null || groupType.isEmpty) &&
        !onlyNew &&
        !onlySale &&
        (search == null || search.trim().isEmpty);

    if (isUnfiltered &&
        !forceRefresh &&
        _cachedAllProducts != null &&
        _cachedAllProducts!.isNotEmpty) {
      return _cachedAllProducts!;
    }

    lastError = null;
    try {
      final Map<String, dynamic> params = {
        'active': 'eq.true',
        'order': 'created_at.desc,product_id.asc',
      };

      if (groupType != null && groupType.isEmpty == false) {
        params['select'] = '*,categories!inner(group_type)';
        params['categories.group_type'] = 'eq.$groupType';
      } else {
        params['select'] = '*';
      }

      if (categoryId != null) {
        params['category_id'] = 'eq.$categoryId';
      }
      if (onlyNew) {
        params['is_new_arrival'] = 'eq.true';
      }
      if (onlySale) {
        params['or'] = '(is_clearance.eq.true,original_price.not.is.null)';
      }
      if (search != null && search.trim().isNotEmpty) {
        params['product_name'] = 'ilike.*${search.trim()}*';
      }

      final res = await DioClient.dio.get('/products', queryParameters: params);
      if (res.statusCode == 200 && res.data is List) {
        final list = (res.data as List)
            .map((e) => Product.fromJson(e as Map<String, dynamic>))
            .toList();
        if (isUnfiltered) {
          _cachedAllProducts = list;
        }
        return list;
      }
      lastError = 'Không thể tải danh sách sản phẩm.';
      return isUnfiltered ? (_cachedAllProducts ?? []) : [];
    } catch (e) {
      lastError = DioClient.extractError(e);
      return isUnfiltered ? (_cachedAllProducts ?? []) : [];
    }
  }

  static Future<Product?> getProductDetail(int productId) async {
    try {
      final res = await DioClient.dio.get(
        '/products',
        queryParameters: {
          'product_id': 'eq.$productId',
          'select': '*',
          'limit': 1,
        },
      );
      if (res.statusCode == 200 &&
          res.data is List &&
          (res.data as List).isNotEmpty) {
        return Product.fromJson((res.data as List).first as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Product>> getRelatedProducts({
    required int categoryId,
    required int excludeProductId,
    int limit = 6,
  }) async {
    final all = await getProducts(categoryId: categoryId);
    return all
        .where((p) => p.productId != excludeProductId)
        .take(limit)
        .toList();
  }
}
