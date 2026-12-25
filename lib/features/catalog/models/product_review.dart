/// Model đánh giá sản phẩm (khớp bảng/view public.view_product_reviews)
class ProductReview {
  final int reviewId;
  final int productId;
  final int userId;
  final int orderId;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final String fullName;
  final String username;

  const ProductReview({
    required this.reviewId,
    required this.productId,
    required this.userId,
    required this.orderId,
    required this.rating,
    required this.comment,
    required this.createdAt,
    required this.fullName,
    required this.username,
  });

  String get displayAuthor =>
      fullName.trim().isNotEmpty ? fullName.trim() : username;

  factory ProductReview.fromJson(Map<String, dynamic> json) {
    return ProductReview(
      reviewId: (json['review_id'] as num?)?.toInt() ?? 0,
      productId: (json['product_id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      orderId: (json['order_id'] as num?)?.toInt() ?? 0,
      rating: ((json['rating'] as num?)?.toInt() ?? 5).clamp(1, 5),
      comment: json['comment'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      fullName: json['full_name'] as String? ?? '',
      username: json['username'] as String? ?? 'Khách hàng',
    );
  }
}
