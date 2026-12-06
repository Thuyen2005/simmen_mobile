import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

/// Card sản phẩm 3:4 chuẩn editorial: nút Tim Wishlist + Thêm nhanh + giá tabular
class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final VoidCallback onQuickAdd;
  final String? heroTag;

  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    required this.onQuickAdd,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final discount = product.discountPercent;
    final photo = AppImage(
      path: product.image,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      borderRadius: BorderRadius.circular(2),
    );

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.studioGray,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: heroTag != null
                      ? Hero(tag: heroTag!, child: photo)
                      : photo,
                ),
                // Nhãn góc trên trái: XẢ HÀNG / NEW / -xx%
                if (product.isClearance)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      color: AppColors.ink,
                      child: const Text(
                        'XẢ HÀNG',
                        style: TextStyle(
                          color: AppColors.pureWhite,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  )
                else if (product.isNewArrival)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      color: Colors.white.withValues(alpha: 0.92),
                      child: const Text(
                        'NEW',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),

                // Nút Tim Wishlist ở góc trên phải
                Positioned(
                  top: 6,
                  right: 6,
                  child: ValueListenableBuilder<Set<int>>(
                    valueListenable: WishlistController.instance.favoriteIds,
                    builder: (context, favIds, _) {
                      final isFav = favIds.contains(product.productId);
                      return GestureDetector(
                        onTap: () => WishlistController.instance
                            .toggle(product.productId),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.hairline,
                              width: 0.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: AnimatedScale(
                            scale: isFav ? 1.15 : 1.0,
                            duration: const Duration(milliseconds: 160),
                            child: Icon(
                              isFav ? AppIcons.heartActive : AppIcons.heart,
                              size: 14.5,
                              color: isFav ? AppColors.saleRed : AppColors.ink,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Overlay hết hàng
                if (!product.isInStock)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.45),
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        color: AppColors.ink,
                        child: const Text(
                          'HẾT HÀNG',
                          style: TextStyle(
                            color: AppColors.pureWhite,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Nút thêm nhanh góc dưới phải
                if (product.isInStock)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onQuickAdd();
                      },
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.hairline,
                            width: 0.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          AppIcons.bagAdd,
                          size: 14.5,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            product.productName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.cardTitle,
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 5,
            runSpacing: 2,
            children: [
              Text(
                AppFormatters.formatVnd(product.price),
                style: AppTypography.priceRegular,
              ),
              if (discount > 0 && product.originalPrice != null) ...[
                Text(
                  AppFormatters.formatVnd(product.originalPrice!),
                  style: AppTypography.priceStrike,
                ),
                Text(
                  '-$discount%',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.saleRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
