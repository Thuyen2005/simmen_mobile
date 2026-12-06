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
import 'package:simmen_mobile/features/catalog/models/product.dart';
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
  int _quantity = 1;
  int _selectedTab = 0;
  List<Product> _relatedProducts = [];

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    _selectedSize = _product.sizes.isNotEmpty ? _product.sizes.first : 'L';
    _loadDetailsAndRelated();
  }

  Future<void> _loadDetailsAndRelated() async {
    final detailFuture = CatalogRepository.getProductDetail(_product.productId);
    final relatedFuture = CatalogRepository.getRelatedProducts(
      categoryId: _product.categoryId,
      excludeProductId: _product.productId,
    );
    final latest = await detailFuture;
    final related = await relatedFuture;
    if (!mounted) return;
    setState(() {
      if (latest != null) {
        _product = latest;
        if (_quantity > _product.stock && _product.stock > 0) {
          _quantity = _product.stock;
        }
      }
      _relatedProducts = related;
    });
  }

  void _openFullScreenPhoto() {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(
              _product.productName,
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 3.5,
              child: AppImage(
                path: _product.image,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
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
        SnackBar(content: Text(err), backgroundColor: AppColors.saleRed),
      );
      return;
    }

    if (buyNow) {
      AppPageRoute.push(context, const CheckoutScreen());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.ink,
          content: Text(
            'Đã thêm ${_product.productName} (Size $_selectedSize) vào giỏ',
          ),
          action: SnackBarAction(
            label: 'XEM GIỎ',
            textColor: Colors.white,
            onPressed: () => AppPageRoute.push(context, const CartScreen()),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final discount = _product.discountPercent;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // SliverAppBar co giãn mượt khi cuộn + nút Back / Tim / Giỏ hàng
          SliverAppBar(
            expandedHeight: 430,
            pinned: true,
            backgroundColor: AppColors.pureWhite,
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
                      iconColor: isFav ? AppColors.saleRed : AppColors.ink,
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
                onTap: _openFullScreenPhoto,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: AppColors.studioGray,
                      child: widget.heroTag != null
                          ? Hero(
                              tag: widget.heroTag!,
                              child: AppImage(
                                path: _product.image,
                                fit: BoxFit.cover,
                              ),
                            )
                          : AppImage(
                              path: _product.image,
                              fit: BoxFit.cover,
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
                          color: AppColors.ink,
                          child: const Text(
                            'XẢ HÀNG',
                            style: TextStyle(
                              color: AppColors.pureWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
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
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(AppIcons.zoomIn, size: 14, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Phóng to',
                              style: TextStyle(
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
                        _product.isInStock
                            ? AppIcons.checkCircle
                            : AppIcons.cancelCircle,
                        size: 15,
                        color: _product.isInStock
                            ? AppColors.successGreen
                            : AppColors.saleRed,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _product.isInStock
                            ? 'Còn hàng (${_product.stock} sản phẩm)'
                            : 'Tạm hết hàng',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _product.isInStock
                              ? AppColors.successGreen
                              : AppColors.saleRed,
                        ),
                      ),
                    ],
                  ),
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
                        child: const Text(
                          'Hướng dẫn chọn size',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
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
                    onSelected: (s) => setState(() => _selectedSize = s),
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
                          border: Border.all(color: AppColors.hairline),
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
                              onPressed: _product.isInStock &&
                                      _quantity < _product.stock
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
                    decoration: const BoxDecoration(
                      border: Border.symmetric(
                        horizontal: BorderSide(color: AppColors.hairline),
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
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: AppColors.hairline),
                      ),
                    ),
                    child: Row(
                      children: [
                        _tabButton('Mô tả sản phẩm', 0),
                        const SizedBox(width: 24),
                        _tabButton('Bảng size chuẩn', 1),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_selectedTab == 0)
                    Text(
                      _product.description.isNotEmpty
                          ? _product.description
                          : 'Thiết kế tối giản chuẩn phong cách SIMMEN Menswear.',
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.textPrimary,
                      ),
                    )
                  else
                    _SizeGuideTable(),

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
        decoration: const BoxDecoration(
          color: AppColors.pureWhite,
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _product.isInStock
                      ? () => _handleAddToCart(buyNow: false)
                      : null,
                  child: const Text('THÊM VÀO GIỎ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _product.isInStock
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
    final active = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? AppColors.ink : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
            color: active ? AppColors.ink : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FloatingCircleButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;
  final int badgeCount;

  const _FloatingCircleButton({
    required this.icon,
    this.iconColor = AppColors.ink,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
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
              backgroundColor: AppColors.ink,
              label: Text('$badgeCount', style: const TextStyle(fontSize: 10)),
              child: Icon(icon, size: 20, color: iconColor),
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
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: AppColors.ink),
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
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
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
    return Table(
      border: const TableBorder(
        top: BorderSide(color: AppColors.hairline),
        bottom: BorderSide(color: AppColors.hairline),
        horizontalInside: BorderSide(color: AppColors.hairline),
      ),
      children: const [
        TableRow(
          decoration: BoxDecoration(color: AppColors.pureWhite),
          children: [
            _Cell('SIZE', bold: true),
            _Cell('CHIỀU CAO', bold: true),
            _Cell('CÂN NẶNG', bold: true),
          ],
        ),
        TableRow(children: [_Cell('M'), _Cell('1m60 - 1m68'), _Cell('52 - 60 kg')]),
        TableRow(children: [_Cell('L'), _Cell('1m68 - 1m74'), _Cell('61 - 69 kg')]),
        TableRow(children: [_Cell('XL'), _Cell('1m74 - 1m80'), _Cell('70 - 78 kg')]),
        TableRow(children: [_Cell('XXL'), _Cell('1m78 - 1m86'), _Cell('79 - 88 kg')]),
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
