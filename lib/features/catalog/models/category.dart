/// Model danh mục sản phẩm (khớp bảng public.categories)
class Category {
  final int categoryId;
  final String categoryName;
  final String description;
  final String groupType; // 'TOPS' hoặc 'BOTTOMS'

  const Category({
    required this.categoryId,
    required this.categoryName,
    this.description = '',
    this.groupType = 'TOPS',
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      categoryId: (json['category_id'] as num?)?.toInt() ?? 0,
      categoryName: json['category_name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      groupType: json['group_type'] as String? ?? 'TOPS',
    );
  }
}
