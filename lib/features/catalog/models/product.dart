/// Model sản phẩm thời trang nam SIMMEN (khớp bảng public.products)
class Product {
  final int productId;
  final String productName;
  final int price;
  final int? originalPrice;
  final int stock;
  final String sizeList;
  final Map<String, int> sizeStocks;
  final String image;
  final List<String> images;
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
    this.sizeStocks = const {},
    required this.image,
    this.images = const [],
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

  /// Danh sách ảnh hiển thị ở slide trang chi tiết (ảnh chính luôn đứng đầu)
  List<String> get galleryImages {
    final result = <String>[];
    final primary = image.trim();
    if (primary.isNotEmpty) {
      result.add(primary);
    }
    for (final item in images) {
      final cleaned = item.trim();
      if (cleaned.isNotEmpty && !result.contains(cleaned)) {
        result.add(cleaned);
      }
    }
    if (result.isEmpty) {
      result.add('assets/images/products/default.jpg');
    }
    return result;
  }

  /// Tồn kho theo size cụ thể (nếu chưa có map sizeStocks thì dùng tồn kho chung)
  int stockForSize(String size) {
    if (sizeStocks.isEmpty) return stock;
    return sizeStocks[size] ?? 0;
  }

  bool isSizeInStock(String size) => active && stockForSize(size) > 0;

  int get effectiveStock => sizeStocks.isEmpty
      ? stock
      : sizeStocks.values.fold<int>(0, (sum, v) => sum + v);

  int get discountPercent {
    if (originalPrice == null || originalPrice! <= price || originalPrice == 0) {
      return 0;
    }
    return (((originalPrice! - price) * 100) / originalPrice!).round();
  }

  bool get isInStock => active && effectiveStock > 0;

  /// Phân bổ đều tổng tồn kho cho danh sách size khi admin nhập nhanh
  static Map<String, int> distributeStock(List<String> sizes, int totalStock) {
    final cleanSizes = sizes.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (cleanSizes.isEmpty) return {};
    final safeTotal = totalStock < 0 ? 0 : totalStock;
    final base = safeTotal ~/ cleanSizes.length;
    final remainder = safeTotal % cleanSizes.length;
    final result = <String, int>{};
    for (var i = 0; i < cleanSizes.length; i++) {
      result[cleanSizes[i]] = base + (i < remainder ? 1 : 0);
    }
    return result;
  }

  static Map<String, int> _parseSizeStocks(dynamic raw) {
    if (raw is! Map) return const {};
    final parsed = <String, int>{};
    raw.forEach((key, value) {
      final k = key.toString().trim();
      final v = (value as num?)?.toInt();
      if (k.isNotEmpty && v != null && v >= 0) {
        parsed[k] = v;
      }
    });
    return parsed;
  }

  static List<String> _parseImages(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final parsedSizeStocks = _parseSizeStocks(json['size_stocks']);
    final rawStock = (json['stock'] as num?)?.toInt() ?? 0;
    final effective = parsedSizeStocks.isNotEmpty
        ? parsedSizeStocks.values.fold<int>(0, (sum, v) => sum + v)
        : rawStock;

    return Product(
      productId: (json['product_id'] as num?)?.toInt() ?? 0,
      productName: json['product_name'] as String? ?? '',
      price: (json['price'] as num?)?.toInt() ?? 0,
      originalPrice: (json['original_price'] as num?)?.toInt(),
      stock: effective,
      sizeList: json['size_list'] as String? ?? 'M,L,XL,XXL',
      sizeStocks: parsedSizeStocks,
      image: json['image'] as String? ?? 'assets/images/products/default.jpg',
      images: _parseImages(json['images']),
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
        'size_stocks': sizeStocks,
        'image': image,
        'images': images,
        'description': description,
        'category_id': categoryId,
        'is_clearance': isClearance,
        'is_new_arrival': isNewArrival,
        'active': active,
        'created_at': createdAt?.toIso8601String(),
      };
}
