import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';

/// Repository phụ trách Đặt hàng, Lịch sử đơn hàng và Hủy đơn (qua RPC Transaction)
class OrderRepository {
  OrderRepository._();

  /// Bộ đếm giúp màn hình Trang chủ & Hồ sơ tự động làm mới khi có thay đổi đơn hàng
  static final ValueNotifier<int> ordersRevision = ValueNotifier<int>(0);
  static String? lastError;

  static Future<ApiResult<int>> createOrder({
    required int userId,
    required String receiverName,
    required String receiverPhone,
    required String shippingAddress,
    required String note,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final res = await DioClient.dio.post(
        '/rpc/create_order',
        data: {
          'p_user_id': userId,
          'p_receiver_name': receiverName.trim(),
          'p_receiver_phone': receiverPhone.trim(),
          'p_shipping_address': shippingAddress.trim(),
          'p_note': note.trim(),
          'p_payment_method': paymentMethod,
          'p_items': items,
        },
      );
      if ((res.statusCode == 200 || res.statusCode == 201) &&
          res.data is Map<String, dynamic>) {
        final orderId = (res.data['order_id'] as num?)?.toInt() ?? 0;
        CatalogRepository.invalidateProductsCache();
        ordersRevision.value++;
        return ApiResult(
          success: true,
          data: orderId,
          message: 'Đặt hàng thành công! Mã đơn #$orderId',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể tạo đơn hàng.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<List<OrderModel>> getMyOrders(int userId) async {
    lastError = null;
    try {
      final res = await DioClient.dio.get(
        '/view_order_details',
        queryParameters: {
          'user_id': 'eq.$userId',
          'order': 'order_date.desc,detail_id.asc',
        },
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

  static Future<ApiResult<void>> cancelOrder({
    required int orderId,
    required int userId,
  }) async {
    try {
      final res = await DioClient.dio.post(
        '/rpc/cancel_order',
        data: {
          'p_order_id': orderId,
          'p_user_id': userId,
        },
      );
      if (res.statusCode == 200) {
        CatalogRepository.invalidateProductsCache();
        ordersRevision.value++;
        return const ApiResult(
          success: true,
          message: 'Đã hủy đơn hàng thành công.',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể hủy đơn hàng.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }
}
