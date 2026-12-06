import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';

/// Nhãn trạng thái đơn hàng tối giản kèm chấm chỉ báo sắc nét
class OrderStatusPill extends StatelessWidget {
  final int status;

  const OrderStatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;

    switch (status) {
      case 0:
        color = AppColors.infoBlue;
        label = 'Đơn mới';
        break;
      case 1:
        color = AppColors.warningAmber;
        label = 'Đang giao';
        break;
      case 2:
        color = AppColors.successGreen;
        label = 'Hoàn thành';
        break;
      case 3:
      default:
        color = AppColors.saleRed;
        label = 'Đã huỷ';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
