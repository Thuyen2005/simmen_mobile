import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/catalog/models/product_review.dart';

/// Repository quản lý Đánh giá sản phẩm (lấy theo sản phẩm, kiểm tra đơn đã đánh giá & gửi đánh giá)
class ReviewRepository {
  ReviewRepository._();

  static Future<List<ProductReview>> getProductReviews(int productId) async {
    try {
      final res = await DioClient.dio.get(
        '/view_product_reviews',
        queryParameters: {
          'product_id': 'eq.$productId',
          'order': 'created_at.desc,review_id.desc',
        },
      );
      if (res.statusCode == 200 && res.data is List) {
        return (res.data as List)
            .map((e) => ProductReview.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Lấy tập product_id đã được người dùng đánh giá trong một đơn hàng
  static Future<Set<int>> getReviewedProductIdsForOrder({
    required int orderId,
    required int userId,
  }) async {
    try {
      final res = await DioClient.dio.get(
        '/product_reviews',
        queryParameters: {
          'order_id': 'eq.$orderId',
          'user_id': 'eq.$userId',
          'select': 'product_id',
        },
      );
      if (res.statusCode == 200 && res.data is List) {
        return (res.data as List)
            .map((e) => ((e as Map)['product_id'] as num?)?.toInt())
            .whereType<int>()
            .toSet();
      }
      return {};
    } catch (_) {
      return {};
    }
  }

  static Future<ApiResult<void>> submitReview({
    required int productId,
    required int userId,
    required int orderId,
    required int rating,
    required String comment,
  }) async {
    final safeRating = rating.clamp(1, 5);
    try {
      final res = await DioClient.dio.post(
        '/product_reviews',
        queryParameters: {'on_conflict': 'order_id,product_id,user_id'},
        data: {
          'product_id': productId,
          'user_id': userId,
          'order_id': orderId,
          'rating': safeRating,
          'comment': comment.trim(),
        },
        options: Options(headers: {'Prefer': 'resolution=merge-duplicates'}),
      );
      if (res.statusCode == 200 ||
          res.statusCode == 201 ||
          res.statusCode == 204) {
        return const ApiResult(
          success: true,
          message: 'Cảm ơn bạn đã gửi đánh giá sản phẩm!',
        );
      }
      return const ApiResult(
        success: false,
        message: 'Không thể gửi đánh giá lúc này.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }
}
