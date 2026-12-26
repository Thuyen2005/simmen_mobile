import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/widgets/empty_state.dart';
import 'package:simmen_mobile/core/widgets/shimmer_box.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/screens/product_detail_screen.dart';
import 'package:simmen_mobile/features/catalog/widgets/product_card.dart';
import 'package:simmen_mobile/features/catalog/widgets/quick_add_sheet.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

/// Màn hình Sản phẩm yêu thích (Wishlist) đồng bộ tức thì theo nút Tim
class WishlistScreen extends StatefulWidget {
  final VoidCallback? onExploreStore;
  final bool showAppBar;

  const WishlistScreen({
    super.key,
    this.onExploreStore,
    this.showAppBar = false,
  });

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  List<Product> _allProducts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts({bool forceRefresh = false}) async {
    if (_allProducts.isEmpty || forceRefresh) {
      setState(() => _isLoading = true);
    }
    final products =
        await CatalogRepository.getProducts(forceRefresh: forceRefresh);
    if (!mounted) return;
    setState(() {
      _allProducts = products;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = ValueListenableBuilder<Set<int>>(
      valueListenable: WishlistController.instance.favoriteIds,
      builder: (context, favIds, _) {
        if (_isLoading) {
          return const ProductGridSkeleton(itemCount: 4);
        }

        final likedProducts = _allProducts
            .where((p) => favIds.contains(p.productId))
            .toList();

        if (likedProducts.isEmpty) {
          return EmptyState(
            icon: AppIcons.heart,
            title: 'Chưa có sản phẩm yêu thích',
            subtitle:
                'Chạm vào biểu tượng trái tim trên sản phẩm để lưu lại những thiết kế bạn ưng ý.',
            actionLabel: 'KHÁM PHÁ CỬA HÀNG',
            onAction: () {
              if (widget.onExploreStore != null) {
                widget.onExploreStore!();
              } else if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
          );
        }

        final colors = context.colors;
        return RefreshIndicator(
          color: colors.ink,
          onRefresh: () => _loadProducts(forceRefresh: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  '${likedProducts.length} sản phẩm đã lưu',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.50,
                  ),
                  itemCount: likedProducts.length,
                  itemBuilder: (context, index) {
                    final product = likedProducts[index];
                    final tag = 'wishlist_${product.productId}';
                    return ProductCard(
                      product: product,
                      heroTag: tag,
                      onTap: () => AppPageRoute.push(
                        context,
                        ProductDetailScreen(product: product, heroTag: tag),
                      ),
                      onQuickAdd: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => QuickAddSheet(product: product),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!widget.showAppBar) return body;

    return Scaffold(
      appBar: AppBar(
        title: const Text('YÊU THÍCH', style: AppTypography.appBarTitle),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: body,
    );
  }
}
