import 'package:flutter/material.dart';

/// Hệ thống kiểu chữ editorial SIMMEN dùng tabularFigures cho giá tiền sắc nét thẳng hàng
class AppTypography {
  static const TextStyle appBarTitle = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.5,
  );

  static const TextStyle priceRegular = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle priceLarge = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle priceStrike = TextStyle(
    fontSize: 11.5,
    color: Color(0xFF9E9E9E),
    decoration: TextDecoration.lineThrough,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
  );

  static const TextStyle microLabel = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.4,
    color: Color(0xFF8C8C96),
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.38,
  );

  AppTypography._();
}
