import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';

/// Bộ chọn Size dạng ô vuông viền sắc nét, hỗ trợ hiển thị tồn kho theo size
class SizeSelector extends StatelessWidget {
  final List<String> sizes;
  final String selectedSize;
  final ValueChanged<String> onSelected;
  final Map<String, int>? sizeStocks;

  const SizeSelector({
    super.key,
    required this.sizes,
    required this.selectedSize,
    required this.onSelected,
    this.sizeStocks,
  });

  @override
  Widget build(BuildContext context) {
    final hasPerSizeStock = sizeStocks != null && sizeStocks!.isNotEmpty;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: sizes.map((size) {
        final stock = hasPerSizeStock ? (sizeStocks![size] ?? 0) : null;
        final isOutOfStock = stock != null && stock <= 0;
        final selected = size == selectedSize;
        return GestureDetector(
          onTap: isOutOfStock ? null : () => onSelected(size),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            constraints: const BoxConstraints(minWidth: 50, minHeight: 42),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isOutOfStock
                  ? AppColors.studioGray
                  : (selected ? AppColors.ink : AppColors.pureWhite),
              border: Border.all(
                color: isOutOfStock
                    ? AppColors.hairline
                    : (selected ? AppColors.ink : AppColors.hairline),
                width: selected && !isOutOfStock ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              size,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                decoration: isOutOfStock ? TextDecoration.lineThrough : null,
                color: isOutOfStock
                    ? AppColors.textMuted
                    : (selected ? AppColors.pureWhite : AppColors.textPrimary),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
