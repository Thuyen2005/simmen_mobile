/// Model sản phẩm thời trang nam SIMMEN (khớp bảng public.products)
class Product {
  final int productId;
  final String productName;
  final int price;
  final int? originalPrice;
  final int stock;
  final String sizeList;
  final String image;
  final String description;
  final int categoryId;
  final bool isClearance;
  final bool isNewArrival;
  final bool active;
  final DateTime? createdAt;

  const Product({
    required this.productId,
    required this.productName,
    required this.price,
    this.originalPrice,
    required this.stock,
    this.sizeList = 'M,L,XL,XXL',
    required this.image,
    this.description = '',
    required this.categoryId,
    this.isClearance = false,
    this.isNewArrival = false,
    this.active = true,
    this.createdAt,
  });

  List<String> get sizes => sizeList
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  int get discountPercent {
    if (originalPrice == null || originalPrice! <= price || originalPrice == 0) {
      return 0;
    }
    return (((originalPrice! - price) * 100) / originalPrice!).round();
  }

  bool get isInStock => active && stock > 0;

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      productId: (json['product_id'] as num?)?.toInt() ?? 0,
      productName: json['product_name'] as String? ?? '',
      price: (json['price'] as num?)?.toInt() ?? 0,
      originalPrice: (json['original_price'] as num?)?.toInt(),
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      sizeList: json['size_list'] as String? ?? 'M,L,XL,XXL',
      image: json['image'] as String? ?? 'assets/images/products/default.jpg',
      description: json['description'] as String? ?? '',
      categoryId: (json['category_id'] as num?)?.toInt() ?? 0,
      isClearance: json['is_clearance'] as bool? ?? false,
      isNewArrival: json['is_new_arrival'] as bool? ?? false,
      active: json['active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'product_name': productName,
        'price': price,
        'original_price': originalPrice,
        'stock': stock,
        'size_list': sizeList,
        'image': image,
        'description': description,
        'category_id': categoryId,
        'is_clearance': isClearance,
        'is_new_arrival': isNewArrival,
        'active': active,
        'created_at': createdAt?.toIso8601String(),
      };
}
