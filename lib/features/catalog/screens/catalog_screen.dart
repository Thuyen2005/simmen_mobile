import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/widgets/empty_state.dart';
import 'package:simmen_mobile/core/widgets/shimmer_box.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/screens/product_detail_screen.dart';
import 'package:simmen_mobile/features/catalog/screens/search_screen.dart';
import 'package:simmen_mobile/features/catalog/widgets/product_card.dart';
import 'package:simmen_mobile/features/catalog/widgets/quick_add_sheet.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';

/// Màn hình Danh mục sản phẩm với BottomSheet Lọc & Sắp xếp chuyên nghiệp
class CatalogScreen extends StatefulWidget {
  final String title;
  final int? initialCategoryId;
  final String? initialGroupType;
  final bool initialOnlyNew;
  final bool initialOnlySale;
  final bool showAppBar;

  const CatalogScreen({
    super.key,
    this.title = 'SẢN PHẨM',
    this.initialCategoryId,
    this.initialGroupType,
    this.initialOnlyNew = false,
    this.initialOnlySale = false,
    this.showAppBar = true,
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  List<Category> _categories = [];
  List<Product> _rawProducts = [];
  List<Product> _visibleProducts = [];
  bool _isLoading = true;
  String? _errorMessage;

  int? _categoryId;
  String? _groupType;
  bool _onlyNew = false;
  bool _onlySale = false;

  String _sortBy = 'NEWEST'; // NEWEST, PRICE_ASC, PRICE_DESC, DISCOUNT_DESC
  String _priceRange = 'ALL'; // ALL, UNDER_400, 400_700, OVER_700
  bool _inStockOnly = false;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId;
    _groupType = widget.initialGroupType;
    _onlyNew = widget.initialOnlyNew;
    _onlySale = widget.initialOnlySale;
    OrderRepository.ordersRevision.addListener(_onOrdersChanged);
    CatalogRepository.catalogRevision.addListener(_onCatalogChanged);
    _loadData();
  }

  @override
  void dispose() {
    OrderRepository.ordersRevision.removeListener(_onOrdersChanged);
    CatalogRepository.catalogRevision.removeListener(_onCatalogChanged);
    super.dispose();
  }

  void _onOrdersChanged() {
    CatalogRepository.invalidateProductsCache(notify: false);
    _loadData(forceRefresh: true);
  }

  void _onCatalogChanged() {
    _loadData(forceRefresh: true);
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    if (_rawProducts.isEmpty || forceRefresh) {
      setState(() => _isLoading = true);
    }
    final catFuture =
        CatalogRepository.getCategories(forceRefresh: forceRefresh);
    final prodFuture = CatalogRepository.getProducts(
      categoryId: _categoryId,
      groupType: _groupType,
      onlyNew: _onlyNew,
      onlySale: _onlySale,
      forceRefresh: forceRefresh,
    );
    final categories = await catFuture;
    final products = await prodFuture;
    if (!mounted) return;
    _errorMessage = CatalogRepository.lastError;
    _categories = categories;
    _rawProducts = products;
    _applyLocalFilters();
  }

  void _applyLocalFilters() {
    var list = List<Product>.from(_rawProducts);

    if (_inStockOnly) {
      list = list.where((p) => p.isInStock).toList();
    }
    if (_priceRange == 'UNDER_400') {
      list = list.where((p) => p.price < 400000).toList();
    } else if (_priceRange == '400_700') {
      list = list
          .where((p) => p.price >= 400000 && p.price <= 700000)
          .toList();
    } else if (_priceRange == 'OVER_700') {
      list = list.where((p) => p.price > 700000).toList();
    }

    if (_sortBy == 'PRICE_ASC') {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else if (_sortBy == 'PRICE_DESC') {
      list.sort((a, b) => b.price.compareTo(a.price));
    } else if (_sortBy == 'DISCOUNT_DESC') {
      list.sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
    }

    setState(() {
      _visibleProducts = list;
      _isLoading = false;
    });
  }

  int get _activeFilterCount {
    int count = 0;
    if (_sortBy != 'NEWEST') count++;
    if (_priceRange != 'ALL') count++;
    if (_inStockOnly) count++;
    return count;
  }

  void _openFilterSheet() {
    String tempSort = _sortBy;
    String tempPrice = _priceRange;
    bool tempInStock = _inStockOnly;

    final colors = context.colors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      builder: (ctx) {
        final sheetColors = ctx.colors;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'LỌC & SẮP XẾP',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              tempSort = 'NEWEST';
                              tempPrice = 'ALL';
                              tempInStock = false;
                            });
                          },
                          child: Text(
                            'Đặt lại',
                            style: TextStyle(
                              color: sheetColors.textSecondary,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    Text(
                      'SẮP XẾP THEO',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: sheetColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _sheetPill(ctx, 'Mới nhất', tempSort == 'NEWEST',
                            () => setSheetState(() => tempSort = 'NEWEST')),
                        _sheetPill(ctx, 'Giá tăng dần', tempSort == 'PRICE_ASC',
                            () => setSheetState(() => tempSort = 'PRICE_ASC')),
                        _sheetPill(ctx, 'Giá giảm dần', tempSort == 'PRICE_DESC',
                            () => setSheetState(() => tempSort = 'PRICE_DESC')),
                        _sheetPill(ctx, 'Giảm sâu nhất', tempSort == 'DISCOUNT_DESC',
                            () => setSheetState(() => tempSort = 'DISCOUNT_DESC')),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'KHOẢNG GIÁ',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: sheetColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _sheetPill(ctx, 'Tất cả', tempPrice == 'ALL',
                            () => setSheetState(() => tempPrice = 'ALL')),
                        _sheetPill(ctx, 'Dưới 400k', tempPrice == 'UNDER_400',
                            () => setSheetState(() => tempPrice = 'UNDER_400')),
                        _sheetPill(ctx, '400k - 700k', tempPrice == '400_700',
                            () => setSheetState(() => tempPrice = '400_700')),
                        _sheetPill(ctx, 'Trên 700k', tempPrice == 'OVER_700',
                            () => setSheetState(() => tempPrice = 'OVER_700')),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: sheetColors.onInk,
                      activeTrackColor: sheetColors.ink,
                      title: const Text(
                        'Chỉ hiển thị sản phẩm còn hàng',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: tempInStock,
                      onChanged: (v) => setSheetState(() => tempInStock = v),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          _sortBy = tempSort;
                          _priceRange = tempPrice;
                          _inStockOnly = tempInStock;
                          Navigator.pop(ctx);
                          _applyLocalFilters();
                        },
                        child: const Text('ÁP DỤNG'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sheetPill(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colors.ink : colors.surface,
          border: Border.all(
            color: selected ? colors.ink : colors.hairline,
          ),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? colors.onInk : colors.textPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final content = Column(
      children: [
        // Thanh lọc danh mục ngang kiểu underline
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.hairline)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _filterButton(
                  'Tất cả',
                  _categoryId == null &&
                      _groupType == null &&
                      !_onlyNew &&
                      !_onlySale,
                  () {
                    _categoryId = null;
                    _groupType = null;
                    _onlyNew = false;
                    _onlySale = false;
                    _loadData();
                  },
                ),
                _filterButton('TOPS', _groupType == 'TOPS', () {
                  _categoryId = null;
                  _groupType = 'TOPS';
                  _onlyNew = false;
                  _onlySale = false;
                  _loadData();
                }),
                _filterButton('BOTTOMS', _groupType == 'BOTTOMS', () {
                  _categoryId = null;
                  _groupType = 'BOTTOMS';
                  _onlyNew = false;
                  _onlySale = false;
                  _loadData();
                }),
                ..._categories.map(
                  (c) => _filterButton(
                    c.categoryName,
                    _categoryId == c.categoryId,
                    () {
                      _categoryId = c.categoryId;
                      _groupType = null;
                      _onlyNew = false;
                      _onlySale = false;
                      _loadData();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),

        // Thanh số lượng & nút mở BottomSheet Lọc & Sắp xếp
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_visibleProducts.length} sản phẩm',
                style: TextStyle(
                  fontSize: 12.5,
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              GestureDetector(
                onTap: _openFilterSheet,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _activeFilterCount > 0
                          ? colors.ink
                          : colors.hairline,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Row(
                    children: [
                      Icon(AppIcons.filter, size: 15, color: colors.ink),
                      const SizedBox(width: 6),
                      Text(
                        _activeFilterCount > 0
                            ? 'Lọc & Sắp xếp ($_activeFilterCount)'
                            : 'Lọc & Sắp xếp',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: _isLoading
              ? const ProductGridSkeleton(itemCount: 6)
              : _visibleProducts.isEmpty && _errorMessage != null
                  ? EmptyState(
                      icon: AppIcons.info,
                      title: 'Không thể kết nối máy chủ',
                      subtitle: _errorMessage,
                      actionLabel: 'THỬ LẠI',
                      onAction: () => _loadData(forceRefresh: true),
                    )
                  : _visibleProducts.isEmpty
                  ? EmptyState(
                      icon: AppIcons.hanger,
                      title: 'Không có sản phẩm khớp bộ lọc',
                      actionLabel: 'XÓA BỘ LỌC',
                      onAction: () {
                        _categoryId = null;
                        _groupType = null;
                        _onlyNew = false;
                        _onlySale = false;
                        _sortBy = 'NEWEST';
                        _priceRange = 'ALL';
                        _inStockOnly = false;
                        _loadData();
                      },
                    )
                  : RefreshIndicator(
                      color: colors.ink,
                      onRefresh: () => _loadData(forceRefresh: true),
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.50,
                        ),
                        itemCount: _visibleProducts.length,
                        itemBuilder: (context, index) {
                          final p = _visibleProducts[index];
                          final tag = 'catalog_${p.productId}';
                          return ProductCard(
                            product: p,
                            heroTag: tag,
                            onTap: () => AppPageRoute.push(
                              context,
                              ProductDetailScreen(product: p, heroTag: tag),
                            ),
                            onQuickAdd: () {
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                builder: (_) => QuickAddSheet(product: p),
                              );
                            },
                          );
                        },
                      ),
                    ),
        ),
      ],
    );

    if (!widget.showAppBar) return content;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: AppTypography.appBarTitle),
        actions: [
          IconButton(
            tooltip: 'Tìm kiếm',
            icon: const Icon(AppIcons.search, size: 21),
            onPressed: () => AppPageRoute.push(context, const SearchScreen()),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: content,
    );
  }

  Widget _filterButton(String label, bool selected, VoidCallback onTap) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(right: 18),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? colors.ink : Colors.transparent,
              width: 1.8,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? colors.ink : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
