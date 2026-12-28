import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/widgets/size_selector.dart';
import 'package:simmen_mobile/features/orders/screens/checkout_screen.dart';

/// Bottom sheet thêm nhanh vào giỏ khi nhấn icon túi trên ProductCard
class QuickAddSheet extends StatefulWidget {
  final Product product;

  const QuickAddSheet({super.key, required this.product});

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  late String _selectedSize;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    final sizes = widget.product.sizes;
    _selectedSize = sizes.firstWhere(
      (s) => widget.product.isSizeInStock(s),
      orElse: () => sizes.isNotEmpty ? sizes.first : 'L',
    );
  }

  void _submit({required bool goCheckout}) {
    final err = CartController.instance.addItem(
      widget.product,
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

    Navigator.pop(context);
    if (goCheckout) {
      AppPageRoute.push(context, const CheckoutScreen());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: context.colors.ink,
          content: Text(
            'Đã thêm ${widget.product.productName} (Size $_selectedSize)',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final p = widget.product;
    final sizeStock = p.stockForSize(_selectedSize);
    final sizeAvailable = p.isSizeInStock(_selectedSize);
    return Container(
      color: colors.surface,
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.md,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppImage(
                path: p.image,
                width: 72,
                height: 96,
                borderRadius: BorderRadius.circular(2),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppFormatters.formatVnd(p.price),
                      style: AppTypography.priceLarge.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sizeAvailable
                          ? 'Size $_selectedSize còn $sizeStock sản phẩm'
                          : 'Size $_selectedSize hiện tạm hết hàng',
                      style: TextStyle(
                        fontSize: 12,
                        color: sizeAvailable
                            ? colors.textSecondary
                            : AppColors.saleRed,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(AppIcons.close, size: 20),
              ),
            ],
          ),
          const Divider(height: 24),
          Text(
            'KÍCH CỠ',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          SizeSelector(
            sizes: p.sizes,
            selectedSize: _selectedSize,
            sizeStocks: p.sizeStocks,
            onSelected: (s) => setState(() {
              _selectedSize = s;
              final maxForSize = p.stockForSize(s);
              if (maxForSize > 0 && _quantity > maxForSize) {
                _quantity = maxForSize;
              } else if (_quantity < 1) {
                _quantity = 1;
              }
            }),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SỐ LƯỢNG',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: colors.textSecondary,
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
                          ? () {
                              HapticFeedback.selectionClick();
                              setState(() => _quantity--);
                            }
                          : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '$_quantity',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(AppIcons.plus, size: 17),
                      onPressed: sizeAvailable && _quantity < sizeStock
                          ? () {
                              HapticFeedback.selectionClick();
                              setState(() => _quantity++);
                            }
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: sizeAvailable
                      ? () {
                          HapticFeedback.selectionClick();
                          _submit(goCheckout: false);
                        }
                      : null,
                  child: const Text('THÊM VÀO GIỎ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: sizeAvailable
                      ? () {
                          HapticFeedback.selectionClick();
                          _submit(goCheckout: true);
                        }
                      : null,
                  child: const Text('MUA NGAY'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
