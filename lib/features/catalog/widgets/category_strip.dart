import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/config/supabase_config.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';

/// Dải danh mục trực quan có ảnh chụp thực tế cho từng nhóm sản phẩm nam
class CategoryStrip extends StatelessWidget {
  final List<Category> categories;
  final List<Product> products;
  final void Function(Category category) onSelect;

  const CategoryStrip({
    super.key,
    required this.categories,
    this.products = const [],
    required this.onSelect,
  });

  String _thumbnailForCategory(int categoryId) {
    switch (categoryId) {
      case 1:
        return SupabaseConfig.productImageUrl('smn_02.jpg'); // Áo Polo
      case 2:
        return SupabaseConfig.productImageUrl('smn_07.jpg'); // Áo Sơ Mi
      case 3:
        return SupabaseConfig.productImageUrl('smn_14.jpg'); // Áo Thun
      case 4:
        return SupabaseConfig.productImageUrl('smn_19.jpg'); // Quần Tây Âu
      case 5:
        return SupabaseConfig.productImageUrl('smn_25.jpg'); // Quần Jeans & Kaki
      case 6:
        return SupabaseConfig.productImageUrl('smn_31.jpg'); // Áo Khoác & Blazer
      default:
        for (final p in products) {
          if (p.categoryId == categoryId && p.image.trim().isNotEmpty) {
            return p.image;
          }
        }
        return 'assets/images/products/default.jpg';
    }
  }

  String _shortLabel(String name) {
    return name
        .replaceAll(' Nam', '')
        .replaceAll('Quần ', 'Quần ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 126,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final cat = categories[index];
          return GestureDetector(
            onTap: () => onSelect(cat),
            child: SizedBox(
              width: 82,
              child: Column(
                children: [
                  Container(
                    width: 78,
                    height: 94,
                    decoration: BoxDecoration(
                      color: context.colors.subtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: AppImage(
                      path: _thumbnailForCategory(cat.categoryId),
                      width: 78,
                      height: 94,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _shortLabel(cat.categoryName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: context.colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
