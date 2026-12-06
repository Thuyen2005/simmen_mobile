import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';

/// Hệ thống kiểu chữ editorial SIMMEN dùng tabularFigures cho giá tiền sắc nét thẳng hàng
class AppTypography {
  static const TextStyle appBarTitle = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.5,
    color: AppColors.textPrimary,
  );

  static const TextStyle priceRegular = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle priceLarge = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle priceStrike = TextStyle(
    fontSize: 11.5,
    color: AppColors.textMuted,
    decoration: TextDecoration.lineThrough,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
    color: AppColors.textPrimary,
  );

  static const TextStyle microLabel = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.4,
    color: AppColors.textSecondary,
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.38,
  );

  AppTypography._();
}
