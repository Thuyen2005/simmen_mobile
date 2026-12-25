import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';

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
    lastError = null;
    try {
      final res = await DioClient.dio.get(
        '/view_order_details',
        queryParameters: {'order': 'order_date.desc,detail_id.asc'},
      );
      if (res.statusCode == 200 && res.data is List) {
        return OrderModel.groupFromViewRows(res.data as List);
      }
      lastError = 'Không thể tải danh sách đơn hàng.';
      return [];
    } catch (e) {
      lastError = DioClient.extractError(e);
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
    lastError = null;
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
      lastError = 'Không thể tải danh sách sản phẩm.';
      return [];
    } catch (e) {
      lastError = DioClient.extractError(e);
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
    lastError = null;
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
      lastError = 'Không thể tải danh sách tài khoản.';
      return [];
    } catch (e) {
      lastError = DioClient.extractError(e);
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
}
