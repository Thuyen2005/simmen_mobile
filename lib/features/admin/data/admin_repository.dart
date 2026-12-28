import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/models/product_review.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';

/// Thống kê doanh thu theo ngày từ `view_daily_revenue`
class DailyRevenueItem {
  final DateTime? date;
  final int completedOrders;
  final int dailyRevenue;

  const DailyRevenueItem({
    required this.date,
    required this.completedOrders,
    required this.dailyRevenue,
  });

  factory DailyRevenueItem.fromJson(Map<String, dynamic> json) {
    final rawDate = json['revenue_date']?.toString();
    return DailyRevenueItem(
      date: rawDate == null ? null : DateTime.tryParse(rawDate),
      completedOrders: (json['completed_orders'] as num?)?.toInt() ?? 0,
      dailyRevenue: (json['daily_revenue'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Số liệu tổng hợp nhanh cho trang Quản trị SIMMEN
class AdminSummary {
  final int totalRevenue;
  final int pendingOrdersCount;
  final int shippingOrdersCount;
  final int completedOrdersCount;
  final int totalProducts;
  final int lowStockProducts;
  final int totalUsers;
  final int lockedUsers;

  const AdminSummary({
    required this.totalRevenue,
    required this.pendingOrdersCount,
    required this.shippingOrdersCount,
    required this.completedOrdersCount,
    required this.totalProducts,
    required this.lowStockProducts,
    this.totalUsers = 0,
    this.lockedUsers = 0,
  });
}

/// Repository Quản trị viên: quản lý toàn bộ đơn hàng, sản phẩm & tài khoản
class AdminRepository {
  AdminRepository._();

  static String? lastError;
  static String? ordersError;
  static String? productsError;
  static String? usersError;
  static String? revenueError;
  static String? reviewsError;

  static AdminSummary computeSummary(
    List<OrderModel> orders,
    List<Product> products, {
    List<UserModel> users = const [],
  }) {
    final totalRevenue = orders
        .where((o) => o.status == 2)
        .fold<int>(0, (sum, o) => sum + o.totalAmount);
    final pendingCount = orders.where((o) => o.status == 0).length;
    final shippingCount = orders.where((o) => o.status == 1).length;
    final completedCount = orders.where((o) => o.status == 2).length;
    final lowStock = products.where((p) => p.active && p.stock <= 10).length;
    final lockedUsers = users.where((u) => !u.active).length;

    return AdminSummary(
      totalRevenue: totalRevenue,
      pendingOrdersCount: pendingCount,
      shippingOrdersCount: shippingCount,
      completedOrdersCount: completedCount,
      totalProducts: products.length,
      lowStockProducts: lowStock,
      totalUsers: users.length,
      lockedUsers: lockedUsers,
    );
  }

  static Future<List<OrderModel>> getAllOrders() async {
    ordersError = null;
    try {
      final res = await DioClient.dio.get(
        '/view_order_details',
        queryParameters: {'order': 'order_date.desc,detail_id.asc'},
      );
      if (res.statusCode == 200 && res.data is List) {
        return OrderModel.groupFromViewRows(res.data as List);
      }
      ordersError = 'Không thể tải danh sách đơn hàng.';
      lastError = ordersError;
      return [];
    } catch (e) {
      ordersError = DioClient.extractError(e);
      lastError = ordersError;
      return [];
    }
  }

  static Future<ApiResult<void>> updateOrderStatus({
    required OrderModel order,
    required int newStatus,
  }) async {
    if (newStatus == 3 && order.status == 0) {
      return OrderRepository.cancelOrder(
        orderId: order.orderId,
        userId: order.userId,
      );
    }

    final validTransition = (order.status == 0 && newStatus == 1) ||
        (order.status == 1 && newStatus == 2);
    if (!validTransition) {
      return const ApiResult(
        success: false,
        message: 'Không thể chuyển trạng thái đơn hàng này.',
      );
    }

    try {
      final res = await DioClient.dio.patch(
        '/orders',
        queryParameters: {'order_id': 'eq.${order.orderId}'},
        data: {'status': newStatus},
      );
      if (res.statusCode == 200 || res.statusCode == 204) {
        OrderRepository.ordersRevision.value++;
        return ApiResult(
          success: true,
          message: newStatus == 1
              ? 'Đã xác nhận giao đơn #${order.orderId}.'
              : 'Đơn #${order.orderId} đã hoàn thành.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Cập nhật trạng thái đơn hàng thất bại.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<List<Product>> getAllProducts() async {
    productsError = null;
    try {
      final res = await DioClient.dio.get(
        '/products',
        queryParameters: {
          'select': '*',
          'order': 'created_at.desc,product_id.asc',
        },
      );
      if (res.statusCode == 200 && res.data is List) {
        return (res.data as List)
            .map((e) => Product.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      productsError = 'Không thể tải danh sách sản phẩm.';
      lastError = productsError;
      return [];
    } catch (e) {
      productsError = DioClient.extractError(e);
      lastError = productsError;
      return [];
    }
  }

  static Future<ApiResult<Product>> saveProduct({
    int? productId,
    required String productName,
    required int price,
    int? originalPrice,
    required int stock,
    required String sizeList,
    Map<String, int>? sizeStocks,
    required String image,
    List<String>? images,
    required String description,
    required int categoryId,
    required bool isNewArrival,
    required bool isClearance,
    required bool active,
  }) async {
    final cleanImage = image.trim();
    final cleanSizeStocks = sizeStocks ?? const {};
    final effectiveStock = cleanSizeStocks.isNotEmpty
        ? cleanSizeStocks.values.fold<int>(0, (sum, v) => sum + v)
        : stock;
    final cleanGallery = <String>{
      if (cleanImage.isNotEmpty) cleanImage,
      ...?images?.map((e) => e.trim()).where((e) => e.isNotEmpty),
    }.toList();

    final payload = {
      'product_name': productName.trim(),
      'price': price,
      'original_price': originalPrice,
      'stock': effectiveStock,
      'size_list': sizeList.trim().isEmpty ? 'M,L,XL,XXL' : sizeList.trim(),
      'size_stocks': cleanSizeStocks,
      'image': cleanImage,
      'images': cleanGallery,
      'description': description.trim(),
      'category_id': categoryId,
      'is_new_arrival': isNewArrival,
      'is_clearance': isClearance,
      'active': active,
    };

    try {
      final res = productId == null
          ? await DioClient.dio.post(
              '/products',
              data: payload,
              options: Options(headers: {'Prefer': 'return=representation'}),
            )
          : await DioClient.dio.patch(
              '/products',
              queryParameters: {'product_id': 'eq.$productId'},
              data: payload,
              options: Options(headers: {'Prefer': 'return=representation'}),
            );

      if ((res.statusCode == 200 || res.statusCode == 201) &&
          res.data is List &&
          (res.data as List).isNotEmpty) {
        final saved =
            Product.fromJson((res.data as List).first as Map<String, dynamic>);
        CatalogRepository.invalidateProductsCache();
        return ApiResult(
          success: true,
          data: saved,
          message: productId == null
              ? 'Đã thêm sản phẩm mới thành công!'
              : 'Đã cập nhật sản phẩm.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể lưu thông tin sản phẩm.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<ApiResult<void>> toggleProductActive({
    required int productId,
    required bool active,
  }) async {
    try {
      final res = await DioClient.dio.patch(
        '/products',
        queryParameters: {'product_id': 'eq.$productId'},
        data: {'active': active},
      );
      if (res.statusCode == 200 || res.statusCode == 204) {
        CatalogRepository.invalidateProductsCache();
        return ApiResult(
          success: true,
          message: active ? 'Đã mở bán lại sản phẩm.' : 'Đã ẩn sản phẩm.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể thay đổi trạng thái sản phẩm.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<List<UserModel>> getAllUsers() async {
    usersError = null;
    try {
      final res = await DioClient.dio.get(
        '/users',
        queryParameters: {
          'select':
              'user_id,username,full_name,phone,email,address,role,active,created_at',
          'order': 'role.desc,user_id.asc',
        },
      );
      if (res.statusCode == 200 && res.data is List) {
        return (res.data as List)
            .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      usersError = 'Không thể tải danh sách tài khoản.';
      lastError = usersError;
      return [];
    } catch (e) {
      usersError = DioClient.extractError(e);
      lastError = usersError;
      return [];
    }
  }

  static Future<ApiResult<void>> toggleUserActive({
    required int userId,
    required bool active,
  }) async {
    try {
      final res = await DioClient.dio.patch(
        '/users',
        queryParameters: {'user_id': 'eq.$userId'},
        data: {'active': active},
      );
      if (res.statusCode == 200 || res.statusCode == 204) {
        return ApiResult(
          success: true,
          message:
              active ? 'Đã mở khoá tài khoản.' : 'Đã khoá tài khoản.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể cập nhật trạng thái tài khoản.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<ApiResult<void>> updateUserRole({
    required int userId,
    required int role,
  }) async {
    if (role != 0 && role != 1) {
      return const ApiResult(
        success: false,
        message: 'Quyền tài khoản không hợp lệ.',
      );
    }
    try {
      final res = await DioClient.dio.patch(
        '/users',
        queryParameters: {'user_id': 'eq.$userId'},
        data: {'role': role},
      );
      if (res.statusCode == 200 || res.statusCode == 204) {
        return ApiResult(
          success: true,
          message: role == 1
              ? 'Đã cấp quyền Quản trị viên.'
              : 'Đã chuyển về Khách hàng.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể cập nhật quyền tài khoản.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  /// Tạo mới hoặc cập nhật danh mục sản phẩm
  static Future<ApiResult<Category>> saveCategory({
    int? categoryId,
    required String categoryName,
    String description = '',
    required String groupType,
  }) async {
    final cleanName = categoryName.trim();
    if (cleanName.isEmpty) {
      return const ApiResult(
        success: false,
        message: 'Vui lòng nhập tên danh mục.',
      );
    }
    final normalizedGroup = groupType == 'BOTTOMS' ? 'BOTTOMS' : 'TOPS';
    final payload = <String, dynamic>{
      'category_name': cleanName,
      'description': description.trim(),
      'group_type': normalizedGroup,
    };

    try {
      final isEdit = categoryId != null;
      final res = isEdit
          ? await DioClient.dio.patch(
              '/categories',
              queryParameters: {'category_id': 'eq.$categoryId'},
              data: payload,
              options: Options(headers: const {'Prefer': 'return=representation'}),
            )
          : await DioClient.dio.post(
              '/categories',
              data: payload,
              options: Options(headers: const {'Prefer': 'return=representation'}),
            );

      if (res.statusCode == 200 || res.statusCode == 201) {
        CatalogRepository.invalidateCategoriesCache();
        final list = res.data is List ? res.data as List : const [];
        final item = list.isNotEmpty
            ? Category.fromJson(Map<String, dynamic>.from(list.first as Map))
            : null;
        return ApiResult(
          success: true,
          message: isEdit
              ? 'Đã cập nhật danh mục.'
              : 'Đã thêm danh mục mới.',
          data: item,
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể lưu danh mục.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  /// Xoá danh mục (chặn an toàn nếu danh mục đang chứa sản phẩm)
  static Future<ApiResult<void>> deleteCategory(int categoryId) async {
    try {
      final res = await DioClient.dio.delete(
        '/categories',
        queryParameters: {'category_id': 'eq.$categoryId'},
      );
      if (res.statusCode == 200 || res.statusCode == 204) {
        CatalogRepository.invalidateCategoriesCache();
        return const ApiResult(
          success: true,
          message: 'Đã xoá danh mục.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể xoá danh mục.',
      );
    } catch (e) {
      final extracted = DioClient.extractError(e);
      final raw = '${e.toString()} $extracted'.toLowerCase();
      if (raw.contains('23503') ||
          raw.contains('foreign key') ||
          raw.contains('products_category_id_fkey')) {
        return const ApiResult(
          success: false,
          message: 'Không thể xoá danh mục đang có sản phẩm.',
        );
      }
      return ApiResult(success: false, message: extracted);
    }
  }

  /// Doanh thu theo ngày từ view_daily_revenue (đơn hoàn thành)
  static Future<List<DailyRevenueItem>> getDailyRevenue({int limit = 14}) async {
    revenueError = null;
    try {
      final res = await DioClient.dio.get(
        '/view_daily_revenue',
        queryParameters: {
          'order': 'revenue_date.desc',
          'limit': '$limit',
        },
      );
      if (res.statusCode == 200 && res.data is List) {
        return (res.data as List)
            .map((e) => DailyRevenueItem.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ))
            .toList();
      }
      revenueError = 'Không thể tải báo cáo doanh thu.';
      lastError = revenueError;
    } catch (e) {
      revenueError = DioClient.extractError(e);
      lastError = revenueError;
    }
    return const [];
  }

  /// Danh sách đánh giá sản phẩm mới nhất để Admin kiểm duyệt
  static Future<List<ProductReview>> getAllReviews({int limit = 100}) async {
    reviewsError = null;
    try {
      final res = await DioClient.dio.get(
        '/view_product_reviews',
        queryParameters: {
          'order': 'created_at.desc,review_id.desc',
          'limit': '$limit',
        },
      );
      if (res.statusCode == 200 && res.data is List) {
        return (res.data as List)
            .map((e) => ProductReview.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ))
            .toList();
      }
      reviewsError = 'Không thể tải danh sách đánh giá.';
      lastError = reviewsError;
    } catch (e) {
      reviewsError = DioClient.extractError(e);
      lastError = reviewsError;
    }
    return const [];
  }

  /// Xoá đánh giá vi phạm / spam
  static Future<ApiResult<void>> deleteReview(int reviewId) async {
    try {
      final res = await DioClient.dio.delete(
        '/product_reviews',
        queryParameters: {'review_id': 'eq.$reviewId'},
      );
      if (res.statusCode == 200 || res.statusCode == 204) {
        return const ApiResult(
          success: true,
          message: 'Đã xoá đánh giá.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể xoá đánh giá.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }
}
