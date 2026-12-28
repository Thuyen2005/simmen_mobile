import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/constants/brand_info.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/empty_state.dart';
import 'package:simmen_mobile/features/cart/models/cart_item.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/orders/screens/checkout_screen.dart';

/// Màn hình Giỏ hàng tối giản theo phong cách editorial
class CartScreen extends StatelessWidget {
  final VoidCallback? onContinueShopping;
  final bool showAppBar;

  const CartScreen({
    super.key,
    this.onContinueShopping,
    this.showAppBar = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showAppBar
          ? AppBar(
              title: const Text('GIỎ HÀNG', style: AppTypography.appBarTitle),
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1),
              ),
            )
          : null,
      body: ValueListenableBuilder<List<CartItem>>(
        valueListenable: CartController.instance.items,
        builder: (context, items, _) {
          if (items.isEmpty) {
            return EmptyState(
              icon: AppIcons.bag,
              title: 'Giỏ hàng của bạn đang trống',
              subtitle: 'Hãy khám phá bộ sưu tập thời trang nam SIMMEN mới nhất.',
              actionLabel: 'TIẾP TỤC MUA SẮM',
              onAction: () {
                if (onContinueShopping != null) {
                  onContinueShopping!();
                } else if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
            );
          }

          final cart = CartController.instance;
          final remaining = cart.remainingForFreeShipping;
          final progress =
              (cart.subtotal / BrandInfo.freeShippingThreshold).clamp(0.0, 1.0);
          final totalSavings = items.fold<int>(0, (sum, item) {
            final orig = item.product.originalPrice;
            if (orig != null && orig > item.product.price) {
              return sum + (orig - item.product.price) * item.quantity;
            }
            return sum;
          });

          final colors = context.colors;
          return Column(
            children: [
              // Thanh tiến trình Freeship tối giản
              Container(
                width: double.infinity,
                color: colors.surface,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      remaining == 0
                          ? 'Đơn hàng đã đủ điều kiện MIỄN PHÍ VẬN CHUYỂN'
                          : 'Mua thêm ${AppFormatters.formatVnd(remaining)} để được MIỄN PHÍ VẬN CHUYỂN',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 2.5,
                      backgroundColor: colors.hairline,
                      color: remaining == 0
                          ? AppColors.successGreen
                          : colors.ink,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 24),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Dismissible(
                      key: ValueKey('${item.product.productId}_${item.size}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: AppColors.saleRed,
                        child: const Icon(
                          AppIcons.trash,
                          color: Colors.white,
                        ),
                      ),
                      onDismissed: (_) {
                        final removed = item;
                        cart.removeItem(index);
                        ScaffoldMessenger.of(context).clearSnackBars();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: colors.ink,
                            content:
                                Text('Đã xóa ${removed.product.productName}'),
                            action: SnackBarAction(
                              label: 'HOÀN TÁC',
                              textColor: colors.onInk,
                              onPressed: () => cart.insertItem(index, removed),
                            ),
                          ),
                        );
                      },
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppImage(
                            path: item.product.image,
                            width: 74,
                            height: 98,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.product.productName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Size ${item.size}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      AppFormatters.formatVnd(
                                          item.product.price),
                                      style: AppTypography.priceRegular,
                                    ),
                                    if (item.product.originalPrice != null &&
                                        item.product.originalPrice! >
                                            item.product.price) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        AppFormatters.formatVnd(
                                            item.product.originalPrice!),
                                        style: AppTypography.priceStrike,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: colors.hairline),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        cart.updateQuantity(index, -1);
                                      },
                                      child: const Padding(
                                        padding: EdgeInsets.all(6),
                                        child: Icon(AppIcons.minus, size: 15),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Text(
                                        '${item.quantity}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          fontFeatures: [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        final err =
                                            cart.updateQuantity(index, 1);
                                        if (err != null) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                err,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                ),
                                              ),
                                              backgroundColor: AppColors.saleRed,
                                            ),
                                          );
                                        }
                                      },
                                      child: const Padding(
                                        padding: EdgeInsets.all(6),
                                        child: Icon(AppIcons.plus, size: 15),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  cart.removeItem(index);
                                },
                                child: Text(
                                  'Xóa',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.textSecondary,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Tóm tắt đơn hàng cố định phía dưới
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(top: BorderSide(color: colors.hairline)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Tạm tính',
                            style: TextStyle(color: colors.textSecondary),
                          ),
                          Text(
                            AppFormatters.formatVnd(cart.subtotal),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Phí vận chuyển',
                            style: TextStyle(color: colors.textSecondary),
                          ),
                          Text(
                            cart.shippingFee == 0
                                ? 'Miễn phí'
                                : AppFormatters.formatVnd(cart.shippingFee),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: cart.shippingFee == 0
                                  ? AppColors.successGreen
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      if (totalSavings > 0) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Tiết kiệm ưu đãi',
                              style: TextStyle(color: AppColors.successGreen),
                            ),
                            Text(
                              '-${AppFormatters.formatVnd(totalSavings)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.successGreen,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'TỔNG CỘNG',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            AppFormatters.formatVnd(cart.total),
                            style: AppTypography.priceLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            AppPageRoute.push(context, const CheckoutScreen());
                          },
                          child: const Text('TIẾN HÀNH THANH TOÁN'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
