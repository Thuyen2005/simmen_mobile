import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';

/// Bộ chọn Size dạng ô vuông viền sắc nét (chuẩn app thời trang nam)
class SizeSelector extends StatelessWidget {
  final List<String> sizes;
  final String selectedSize;
  final ValueChanged<String> onSelected;

  const SizeSelector({
    super.key,
    required this.sizes,
    required this.selectedSize,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: sizes.map((size) {
        final selected = size == selectedSize;
        return GestureDetector(
          onTap: () => onSelected(size),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            constraints: const BoxConstraints(minWidth: 50, minHeight: 42),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : AppColors.pureWhite,
              border: Border.all(
                color: selected ? AppColors.ink : AppColors.hairline,
                width: selected ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              size,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.pureWhite : AppColors.textPrimary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
