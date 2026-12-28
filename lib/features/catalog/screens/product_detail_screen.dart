import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/section_header.dart';
import 'package:simmen_mobile/features/cart/screens/cart_screen.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/data/review_repository.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/models/product_review.dart';
import 'package:simmen_mobile/features/catalog/widgets/size_selector.dart';
import 'package:simmen_mobile/features/orders/screens/checkout_screen.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

/// Màn hình Chi tiết sản phẩm: SliverAppBar parallax, zoom ảnh, chọn size & gợi ý liên quan
class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final String? heroTag;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.heroTag,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Product _product;
  late String _selectedSize;
  late final PageController _galleryController;
  int _currentImageIndex = 0;
  int _quantity = 1;
  int _selectedTab = 0; // 0: Mô tả, 1: Bảng size, 2: Đánh giá
  List<Product> _relatedProducts = [];
  List<ProductReview> _reviews = [];
  bool _loadingReviews = true;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    final sizes = _product.sizes;
    _selectedSize = sizes.firstWhere(
      (s) => _product.isSizeInStock(s),
      orElse: () => sizes.isNotEmpty ? sizes.first : 'L',
    );
    _galleryController = PageController();
    _loadDetailsAndRelated();
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  Future<void> _loadDetailsAndRelated() async {
    final detailFuture = CatalogRepository.getProductDetail(_product.productId);
    final relatedFuture = CatalogRepository.getRelatedProducts(
      categoryId: _product.categoryId,
      excludeProductId: _product.productId,
    );
    final reviewsFuture = ReviewRepository.getProductReviews(_product.productId);
    final latest = await detailFuture;
    final related = await relatedFuture;
    final reviews = await reviewsFuture;
    if (!mounted) return;
    setState(() {
      if (latest != null) {
        _product = latest;
        final sizes = _product.sizes;
        if (!_product.isSizeInStock(_selectedSize)) {
          _selectedSize = sizes.firstWhere(
            (s) => _product.isSizeInStock(s),
            orElse: () => sizes.isNotEmpty ? sizes.first : 'L',
          );
        }
        final maxForSize = _product.stockForSize(_selectedSize);
        if (_quantity > maxForSize && maxForSize > 0) {
          _quantity = maxForSize;
        }
      }
      _relatedProducts = related;
      _reviews = reviews;
      _loadingReviews = false;
    });
  }

  void _openFullScreenPhoto(int initialIndex) {
    final photos = _product.galleryImages;
    final pageCtrl = PageController(initialPage: initialIndex);
    var activeIdx = initialIndex;
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              title: Text(
                '${_product.productName} (${activeIdx + 1}/${photos.length})',
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
            body: PageView.builder(
              controller: pageCtrl,
              itemCount: photos.length,
              onPageChanged: (i) => setModalState(() => activeIdx = i),
              itemBuilder: (context, index) => Center(
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 3.5,
                  child: AppImage(
                    path: photos[index],
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ).then((_) => pageCtrl.dispose());
  }

  void _handleAddToCart({required bool buyNow}) {
    HapticFeedback.lightImpact();
    final err = CartController.instance.addItem(
      _product,
      size: _selectedSize,
      quantity: _quantity,
    );
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err, style: const TextStyle(color: Colors.white)),
          backgroundColor: AppColors.saleRed,
        ),
      );
      return;
    }

    if (buyNow) {
      AppPageRoute.push(context, const CheckoutScreen());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: context.colors.ink,
          content: Text(
            'Đã thêm ${_product.productName} (Size $_selectedSize) vào giỏ',
          ),
          action: SnackBarAction(
            label: 'XEM GIỎ',
            textColor: context.colors.onInk,
            onPressed: () => AppPageRoute.push(context, const CartScreen()),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final discount = _product.discountPercent;
    final photos = _product.galleryImages;
    final sizeStock = _product.stockForSize(_selectedSize);
    final sizeAvailable = _product.isSizeInStock(_selectedSize);
    final avgRating = _reviews.isEmpty
        ? 0.0
        : _reviews.fold<int>(0, (s, r) => s + r.rating) / _reviews.length;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // SliverAppBar co giãn mượt khi cuộn + nút Back / Tim / Giỏ hàng
          SliverAppBar(
            expandedHeight: 430,
            pinned: true,
            backgroundColor: colors.surface,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: _FloatingCircleButton(
                icon: AppIcons.back,
                onTap: () => Navigator.pop(context),
              ),
            ),
            actions: [
              ValueListenableBuilder<Set<int>>(
                valueListenable: WishlistController.instance.favoriteIds,
                builder: (context, favIds, _) {
                  final isFav = favIds.contains(_product.productId);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: _FloatingCircleButton(
                      icon: isFav ? AppIcons.heartActive : AppIcons.heart,
                      iconColor: isFav ? AppColors.saleRed : colors.ink,
                      onTap: () =>
                          WishlistController.instance.toggle(_product.productId),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder(
                valueListenable: CartController.instance.items,
                builder: (context, _, __) {
                  final count = CartController.instance.totalCount;
                  return Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 8, right: 12),
                    child: _FloatingCircleButton(
                      icon: AppIcons.bag,
                      badgeCount: count,
                      onTap: () => AppPageRoute.push(context, const CartScreen()),
                    ),
                  );
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: GestureDetector(
                onTap: () => _openFullScreenPhoto(_currentImageIndex),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: colors.subtle,
                      child: PageView.builder(
                        controller: _galleryController,
                        itemCount: photos.length,
                        onPageChanged: (i) =>
                            setState(() => _currentImageIndex = i),
                        itemBuilder: (context, index) {
                          final img = AppImage(
                            path: photos[index],
                            fit: BoxFit.cover,
                          );
                          if (index == 0 && widget.heroTag != null) {
                            return Hero(tag: widget.heroTag!, child: img);
                          }
                          return img;
                        },
                      ),
                    ),
                    if (_product.isClearance)
                      Positioned(
                        bottom: 14,
                        left: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          color: colors.ink,
                          child: Text(
                            'XẢ HÀNG',
                            style: TextStyle(
                              color: colors.onInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    if (photos.length > 1)
                      Positioned(
                        bottom: 16,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(photos.length, (i) {
                            final active = i == _currentImageIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: active ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.ink
                                    : Colors.white.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          }),
                        ),
                      ),
                    Positioned(
                      bottom: 14,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        color: Colors.black.withValues(alpha: 0.55),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              AppIcons.zoomIn,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              photos.length > 1
                                  ? '${_currentImageIndex + 1}/${photos.length}'
                                  : 'Phóng to',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Thông tin chi tiết sản phẩm
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SIMMEN MENSWEAR', style: AppTypography.microLabel),
                  const SizedBox(height: 6),
                  Text(
                    _product.productName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        AppFormatters.formatVnd(_product.price),
                        style: AppTypography.priceLarge,
                      ),
                      if (discount > 0 && _product.originalPrice != null) ...[
                        const SizedBox(width: 10),
                        Text(
                          AppFormatters.formatVnd(_product.originalPrice!),
                          style: AppTypography.priceStrike.copyWith(fontSize: 15),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          color: AppColors.saleRed.withValues(alpha: 0.1),
                          child: Text(
                            '-$discount%',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.saleRed,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        sizeAvailable
                            ? AppIcons.checkCircle
                            : AppIcons.cancelCircle,
                        size: 15,
                        color: sizeAvailable
                            ? AppColors.successGreen
                            : AppColors.saleRed,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          sizeAvailable
                              ? 'Size $_selectedSize còn $sizeStock sản phẩm (Tổng kho: ${_product.effectiveStock})'
                              : (_product.isInStock
                                  ? 'Size $_selectedSize tạm hết hàng — vui lòng chọn size khác'
                                  : 'Tạm hết hàng'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: sizeAvailable
                                ? AppColors.successGreen
                                : AppColors.saleRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_reviews.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => setState(() => _selectedTab = 2),
                      child: Row(
                        children: [
                          const Icon(
                            AppIcons.starFill,
                            size: 14,
                            color: Color(0xFFD97706),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${avgRating.toStringAsFixed(1)} (${_reviews.length} đánh giá)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 28),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'KÍCH CỠ (SIZE)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _selectedTab = 1),
                        child: Text(
                          'Hướng dẫn chọn size',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizeSelector(
                    sizes: _product.sizes,
                    selectedSize: _selectedSize,
                    sizeStocks: _product.sizeStocks,
                    onSelected: (s) => setState(() {
                      _selectedSize = s;
                      final maxForSize = _product.stockForSize(s);
                      if (maxForSize > 0 && _quantity > maxForSize) {
                        _quantity = maxForSize;
                      } else if (_quantity < 1) {
                        _quantity = 1;
                      }
                    }),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'SỐ LƯỢNG',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: colors.hairline),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(AppIcons.minus, size: 17),
                              onPressed: _quantity > 1
                                  ? () => setState(() => _quantity--)
                                  : null,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '$_quantity',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(AppIcons.plus, size: 17),
                              onPressed: sizeAvailable && _quantity < sizeStock
                                  ? () => setState(() => _quantity++)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      border: Border.symmetric(
                        horizontal: BorderSide(color: colors.hairline),
                      ),
                    ),
                    child: const Row(
                      children: [
                        _ServiceColumn(
                          icon: AppIcons.returns,
                          title: 'Đổi trả 14 ngày',
                          subtitle: 'Mọi đơn hàng',
                        ),
                        _ServiceColumn(
                          icon: AppIcons.shipping,
                          title: 'Giao toàn quốc',
                          subtitle: 'Freeship từ 500k',
                        ),
                        _ServiceColumn(
                          icon: AppIcons.verified,
                          title: 'Chuẩn form Việt',
                          subtitle: 'Kiểm hàng trước',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: colors.hairline),
                      ),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _tabButton('Mô tả sản phẩm', 0),
                          const SizedBox(width: 24),
                          _tabButton('Bảng size chuẩn', 1),
                          const SizedBox(width: 24),
                          _tabButton(
                            'Đánh giá (${_reviews.length})',
                            2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_selectedTab == 0)
                    Text(
                      _product.description.isNotEmpty
                          ? _product.description
                          : 'Thiết kế tối giản chuẩn phong cách SIMMEN Menswear.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: colors.textPrimary,
                      ),
                    )
                  else if (_selectedTab == 1)
                    _SizeGuideTable()
                  else
                    _ProductReviewsSection(
                      reviews: _reviews,
                      loading: _loadingReviews,
                      averageRating: avgRating,
                    ),

                  // Sản phẩm cùng danh mục
                  if (_relatedProducts.isNotEmpty) ...[
                    const SizedBox(height: 30),
                    const SectionHeader(title: 'SẢN PHẨM CÙNG DANH MỤC'),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 245,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _relatedProducts.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final rel = _relatedProducts[index];
                          return GestureDetector(
                            onTap: () => AppPageRoute.pushReplacement(
                              context,
                              ProductDetailScreen(product: rel),
                            ),
                            child: SizedBox(
                              width: 140,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: AppImage(
                                      path: rel.image,
                                      width: 140,
                                      height: double.infinity,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    rel.productName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.cardTitle,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppFormatters.formatVnd(rel.price),
                                    style: AppTypography.priceRegular,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(top: BorderSide(color: colors.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: sizeAvailable
                      ? () => _handleAddToCart(buyNow: false)
                      : null,
                  child: const Text('THÊM VÀO GIỎ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: sizeAvailable
                      ? () => _handleAddToCart(buyNow: true)
                      : null,
                  child: const Text('MUA NGAY'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabButton(String label, int index) {
    final colors = context.colors;
    final active = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? colors.ink : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
            color: active ? colors.ink : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FloatingCircleButton extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final VoidCallback onTap;
  final int badgeCount;

  const _FloatingCircleButton({
    required this.icon,
    this.iconColor,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.floatingBg,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Badge(
              isLabelVisible: badgeCount > 0,
              backgroundColor: colors.ink,
              textColor: colors.onInk,
              label: Text('$badgeCount', style: const TextStyle(fontSize: 10)),
              child: Icon(icon, size: 20, color: iconColor ?? colors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceColumn extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ServiceColumn({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: colors.ink),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SizeGuideTable extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Table(
      border: TableBorder(
        top: BorderSide(color: colors.hairline),
        bottom: BorderSide(color: colors.hairline),
        horizontalInside: BorderSide(color: colors.hairline),
      ),
      children: [
        TableRow(
          decoration: BoxDecoration(color: colors.surface),
          children: const [
            _Cell('SIZE', bold: true),
            _Cell('CHIỀU CAO', bold: true),
            _Cell('CÂN NẶNG', bold: true),
          ],
        ),
        const TableRow(children: [_Cell('M'), _Cell('1m60 - 1m68'), _Cell('52 - 60 kg')]),
        const TableRow(children: [_Cell('L'), _Cell('1m68 - 1m74'), _Cell('61 - 69 kg')]),
        const TableRow(children: [_Cell('XL'), _Cell('1m74 - 1m80'), _Cell('70 - 78 kg')]),
        const TableRow(children: [_Cell('XXL'), _Cell('1m78 - 1m86'), _Cell('79 - 88 kg')]),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  final String text;
  final bool bold;

  const _Cell(this.text, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
    );
  }
}

class _ProductReviewsSection extends StatelessWidget {
  final List<ProductReview> reviews;
  final bool loading;
  final double averageRating;

  const _ProductReviewsSection({
    required this.reviews,
    required this.loading,
    required this.averageRating,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: CircularProgressIndicator(strokeWidth: 2, color: colors.ink),
        ),
      );
    }

    if (reviews.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        decoration: BoxDecoration(
          color: colors.subtle,
          borderRadius: BorderRadius.circular(2),
        ),
        child: Text(
          'Chưa có đánh giá nào. Hãy đặt mua và hoàn thành đơn hàng để trở thành người đầu tiên đánh giá sản phẩm này.',
          style: TextStyle(
            fontSize: 13,
            color: colors.textSecondary,
            height: 1.45,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.subtle,
            borderRadius: BorderRadius.circular(2),
          ),
          child: Row(
            children: [
              Text(
                averageRating.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: List.generate(5, (i) {
                      final filled = i < averageRating.round();
                      return Icon(
                        filled ? AppIcons.starFill : AppIcons.star,
                        size: 15,
                        color: filled
                            ? const Color(0xFFD97706)
                            : colors.textMuted,
                      );
                    }),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Dựa trên ${reviews.length} đánh giá đã mua hàng',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: reviews.length,
          separatorBuilder: (_, __) => const Divider(height: 20),
          itemBuilder: (context, index) {
            final rev = reviews[index];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      rev.displayAuthor,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      AppFormatters.formatDate(rev.createdAt),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: List.generate(5, (i) {
                    return Icon(
                      i < rev.rating ? AppIcons.starFill : AppIcons.star,
                      size: 13,
                      color: i < rev.rating
                          ? const Color(0xFFD97706)
                          : colors.textMuted,
                    );
                  }),
                ),
                if (rev.comment.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    rev.comment,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
