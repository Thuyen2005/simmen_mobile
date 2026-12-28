import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/empty_state.dart';
import 'package:simmen_mobile/core/widgets/section_header.dart';
import 'package:simmen_mobile/core/widgets/shimmer_box.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/screens/catalog_screen.dart';
import 'package:simmen_mobile/features/catalog/screens/product_detail_screen.dart';
import 'package:simmen_mobile/features/catalog/widgets/category_strip.dart';
import 'package:simmen_mobile/features/catalog/widgets/hero_carousel.dart';
import 'package:simmen_mobile/features/catalog/widgets/product_card.dart';
import 'package:simmen_mobile/features/catalog/widgets/quick_add_sheet.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';

/// Màn hình Trang chủ cửa hàng SIMMEN chuẩn editorial menswear
class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenCatalogTab;

  const HomeScreen({super.key, required this.onOpenCatalogTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Category> _categories = [];
  List<Product> _allProducts = [];
  List<Product> _curatedProducts = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _activeTab = 'ALL'; // ALL, TOPS, BOTTOMS, NEW, SALE

  @override
  void initState() {
    super.initState();
    OrderRepository.ordersRevision.addListener(_onOrdersChanged);
    CatalogRepository.catalogRevision.addListener(_onOrdersChanged);
    _loadHomeData();
  }

  @override
  void dispose() {
    OrderRepository.ordersRevision.removeListener(_onOrdersChanged);
    CatalogRepository.catalogRevision.removeListener(_onOrdersChanged);
    super.dispose();
  }

  void _onOrdersChanged() => _loadHomeData(forceRefresh: true);

  Future<void> _loadHomeData({bool forceRefresh = false}) async {
    if (_allProducts.isEmpty) {
      setState(() => _isLoading = true);
    }
    final catFuture =
        CatalogRepository.getCategories(forceRefresh: forceRefresh);
    final prodFuture =
        CatalogRepository.getProducts(forceRefresh: forceRefresh);
    final categories = await catFuture;
    final products = await prodFuture;
    if (!mounted) return;
    _errorMessage = CatalogRepository.lastError;
    _categories = categories;
    _allProducts = products;
    _applyTab(_activeTab);
  }

  void _applyTab(String tab) {
    List<Product> list;
    if (tab == 'ALL') {
      list = _allProducts;
    } else if (tab == 'TOPS' || tab == 'BOTTOMS') {
      final matchingIds = _categories
          .where((c) => c.groupType == tab)
          .map((c) => c.categoryId)
          .toSet();
      list = _allProducts
          .where((p) => matchingIds.contains(p.categoryId))
          .toList();
    } else if (tab == 'NEW') {
      list = _allProducts.where((p) => p.isNewArrival).toList();
    } else {
      list = _allProducts
          .where((p) => p.isClearance || p.discountPercent > 0)
          .toList();
    }

    setState(() {
      _activeTab = tab;
      _curatedProducts = list.take(8).toList();
      _isLoading = false;
    });
  }

  void _openCatalog({
    String title = 'BỘ SƯU TẬP SIMMEN',
    int? categoryId,
    String? groupType,
    bool onlyNew = false,
    bool onlySale = false,
  }) {
    AppPageRoute.push(
      context,
      CatalogScreen(
        title: title,
        initialCategoryId: categoryId,
        initialGroupType: groupType,
        initialOnlyNew: onlyNew,
        initialOnlySale: onlySale,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final newArrivals =
        _allProducts.where((p) => p.isNewArrival).take(8).toList();

    return RefreshIndicator(
      color: context.colors.ink,
      onRefresh: () => _loadHomeData(forceRefresh: true),
      child: CustomScrollView(
        slivers: [
          // 1. Hero Editorial Carousel 3 slide
          SliverToBoxAdapter(
            child: HeroCarousel(
              onExploreNew: () =>
                  _openCatalog(title: 'NEW ARRIVALS', onlyNew: true),
              onExploreOuterwear: () =>
                  _openCatalog(title: 'ÁO KHOÁC & BLAZER', categoryId: 6),
              onExploreTailoring: () =>
                  _openCatalog(title: 'QUẦN TÂY ÂU', categoryId: 4),
            ),
          ),

          // 2. Dải Danh mục có ảnh chụp thực tế
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 26, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SectionHeader(
                      title: 'DANH MỤC',
                      actionLabel: 'Tất cả',
                      onAction: widget.onOpenCatalogTab,
                    ),
                  ),
                  const SizedBox(height: 12),
                  CategoryStrip(
                    categories: _categories,
                    products: _allProducts,
                    onSelect: (cat) => _openCatalog(
                      title: cat.categoryName.toUpperCase(),
                      categoryId: cat.categoryId,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Kệ hàng ngang NEW ARRIVALS
          if (newArrivals.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 26, bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SectionHeader(
                        title: 'NEW ARRIVALS',
                        actionLabel: 'Xem tất cả',
                        onAction: () =>
                            _openCatalog(title: 'NEW ARRIVALS', onlyNew: true),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 270,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: newArrivals.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final p = newArrivals[index];
                          final tag = 'home_new_${p.productId}';
                          return GestureDetector(
                            onTap: () => AppPageRoute.push(
                              context,
                              ProductDetailScreen(product: p, heroTag: tag),
                            ),
                            child: SizedBox(
                              width: 156,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Hero(
                                      tag: tag,
                                      child: AppImage(
                                        path: p.image,
                                        width: 156,
                                        height: double.infinity,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    p.productName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.cardTitle,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppFormatters.formatVnd(p.price),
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
                ),
              ),
            ),

          // 4. Tiêu đề Gợi ý & Thanh lọc gạch chân
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 26, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    title: 'GỢI Ý CHO BẠN',
                    actionLabel: 'Tất cả',
                    onAction: widget.onOpenCatalogTab,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: context.colors.hairline),
                      ),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _underlineTab('Tất cả', 'ALL'),
                          _underlineTab('TOPS', 'TOPS'),
                          _underlineTab('BOTTOMS', 'BOTTOMS'),
                          _underlineTab('Mới về', 'NEW'),
                          _underlineTab('Xả hàng', 'SALE'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 5. Lưới gợi ý (tối đa 8 sản phẩm + nút Xem tất cả sản phẩm)
          if (_isLoading)
            const SliverToBoxAdapter(
              child: ProductGridSkeleton(itemCount: 4, shrinkWrap: true),
            )
          else if (_allProducts.isEmpty && _errorMessage != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: EmptyState(
                  icon: AppIcons.info,
                  title: 'Không thể kết nối máy chủ',
                  subtitle: _errorMessage,
                  actionLabel: 'THỬ LẠI',
                  onAction: () => _loadHomeData(forceRefresh: true),
                ),
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.50,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final product = _curatedProducts[index];
                    final tag = 'home_grid_${product.productId}';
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
                  childCount: _curatedProducts.length,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: OutlinedButton(
                  onPressed: widget.onOpenCatalogTab,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'XEM TẤT CẢ SẢN PHẨM (${_allProducts.length})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(AppIcons.arrowRight, size: 15),
                    ],
                  ),
                ),
              ),
            ),
          ],

          // 6. Dải cam kết dịch vụ tinh gọn cuối trang
          const SliverToBoxAdapter(
            child: Column(
              children: [
                Divider(height: 1),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 20, 16, 28),
                  child: Row(
                    children: [
                      _FooterBadge(AppIcons.returns, 'Đổi trả 14 ngày'),
                      _FooterBadge(AppIcons.shipping, 'Freeship từ 500k'),
                      _FooterBadge(AppIcons.verified, 'Chuẩn form Việt'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _underlineTab(String label, String tabKey) {
    final colors = context.colors;
    final active = _activeTab == tabKey;
    return GestureDetector(
      onTap: () => _applyTab(tabKey),
      child: Container(
        margin: const EdgeInsets.only(right: 22),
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

class _FooterBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FooterBadge(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Icon(icon, size: 15, color: context.colors.ink),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
