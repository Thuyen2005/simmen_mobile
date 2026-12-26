import 'dart:async';
import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/empty_state.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/screens/product_detail_screen.dart';
import 'package:simmen_mobile/features/catalog/widgets/product_card.dart';
import 'package:simmen_mobile/features/catalog/widgets/quick_add_sheet.dart';

/// Màn hình Tìm kiếm sản phẩm: từ khóa phổ biến + gợi ý nổi bật khi chưa nhập
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<Product> _featured = [];
  List<Product> _results = [];
  bool _isLoading = false;

  static const _quickTags = [
    'Polo',
    'Blazer',
    'Oxford',
    'Jeans',
    'Quần tây',
    'Bomber',
  ];

  @override
  void initState() {
    super.initState();
    _loadFeatured();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadFeatured() async {
    final items = await CatalogRepository.getProducts();
    if (!mounted) return;
    setState(() => _featured = items.take(4).toList());
  }

  Future<void> _search(String keyword) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = [];
        _isLoading = false;
      });
      return;
    }

    setState(() => _isLoading = true);
    final items = await CatalogRepository.getProducts(search: trimmed);
    if (!mounted) return;
    setState(() {
      _results = items;
      _isLoading = false;
    });
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _results = [];
        _isLoading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(value));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasQuery = _controller.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Container(
          height: 40,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: colors.subtle,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colors.hairline),
          ),
          alignment: Alignment.center,
          child: TextField(
            controller: _controller,
            autofocus: true,
            onChanged: _onChanged,
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
              hintText: 'Tìm kiếm áo polo, sơ mi, quần tây...',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              prefixIcon: const Icon(AppIcons.search, size: 17),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 38,
                minHeight: 38,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              suffixIcon: _controller.text.isNotEmpty
                  ? IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(AppIcons.close, size: 17),
                      onPressed: () {
                        _controller.clear();
                        _search('');
                      },
                    )
                  : null,
            ),
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: !hasQuery
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TÌM KIẾM PHỔ BIẾN',
                    style: AppTypography.microLabel,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _quickTags.map((tag) {
                      return GestureDetector(
                        onTap: () {
                          _controller.text = tag;
                          _search(tag);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: colors.hairline),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            tag,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (_featured.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    const Text(
                      'GỢI Ý NỔI BẬT',
                      style: AppTypography.microLabel,
                    ),
                    const SizedBox(height: 12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.50,
                      ),
                      itemCount: _featured.length,
                      itemBuilder: (context, index) {
                        final p = _featured[index];
                        final tag = 'search_feat_${p.productId}';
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
                  ],
                ],
              ),
            )
          : _isLoading
              ? Center(
                  child: CircularProgressIndicator(color: colors.ink),
                )
              : _results.isEmpty
                  ? const EmptyState(
                      icon: AppIcons.searchOff,
                      title: 'Không tìm thấy sản phẩm phù hợp',
                      subtitle:
                          'Hãy thử từ khóa khác như Polo, Blazer, Jeans.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: _results.length,
                      separatorBuilder: (_, __) => const Divider(height: 22),
                      itemBuilder: (context, index) {
                        final p = _results[index];
                        final discount = p.discountPercent;
                        final tag = 'search_res_${p.productId}';
                        return InkWell(
                          onTap: () => AppPageRoute.push(
                            context,
                            ProductDetailScreen(product: p, heroTag: tag),
                          ),
                          child: Row(
                            children: [
                              Hero(
                                tag: tag,
                                child: AppImage(
                                  path: p.image,
                                  width: 72,
                                  height: 92,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (p.isClearance)
                                      const Padding(
                                        padding: EdgeInsets.only(bottom: 3),
                                        child: Text(
                                          'XẢ HÀNG',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.saleRed,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      p.productName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        Text(
                                          AppFormatters.formatVnd(p.price),
                                          style: AppTypography.priceRegular,
                                        ),
                                        if (discount > 0 &&
                                            p.originalPrice != null)
                                          Text(
                                            AppFormatters.formatVnd(
                                              p.originalPrice!,
                                            ),
                                            style: AppTypography.priceStrike,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}
