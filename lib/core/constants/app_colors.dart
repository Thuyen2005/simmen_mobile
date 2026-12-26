import 'package:flutter/material.dart';

/// Bảng màu tối giản editorial chuẩn thương hiệu thời trang nam SIMMEN (Light & Dark Mode)
class AppColors {
  // Light Mode (Pure White + Crisp Hairlines)
  static const Color ink = Color(0xFF141414);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color canvas = Color(0xFFFFFFFF);
  static const Color studioGray = Color(0xFFF7F7F7);
  static const Color softGray = Color(0xFFFAFAFA);
  static const Color hairline = Color(0xFFEEEEEE);

  static const Color textPrimary = Color(0xFF141414);
  static const Color textSecondary = Color(0xFF6B6B6B);
  static const Color textMuted = Color(0xFF9E9E9E);

  // Dark Mode (Obsidian Editorial)
  static const Color darkCanvas = Color(0xFF0E0E10);
  static const Color darkSurface = Color(0xFF17171A);
  static const Color darkElevated = Color(0xFF222226);
  static const Color darkHairline = Color(0xFF2C2C32);
  static const Color darkInk = Color(0xFFF4F4F5);
  static const Color darkOnInk = Color(0xFF121214);
  static const Color darkTextPrimary = Color(0xFFF4F4F5);
  static const Color darkTextSecondary = Color(0xFFA1A1AA);
  static const Color darkTextMuted = Color(0xFF71717A);

  // Nhấn trạng thái & giá sale (dùng chung cả 2 theme)
  static const Color saleRed = Color(0xFFDC2626);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color infoBlue = Color(0xFF0284C7);
  static const Color warningAmber = Color(0xFFD97706);

  AppColors._();
}

/// Bộ màu thích ứng theo Theme hiện tại (truy cập nhanh qua `context.colors`)
class SimmenPalette {
  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color subtle;
  final Color hairline;
  final Color ink;
  final Color onInk;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color floatingBg;

  const SimmenPalette({
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.subtle,
    required this.hairline,
    required this.ink,
    required this.onInk,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.floatingBg,
  });

  static final light = SimmenPalette(
    isDark: false,
    canvas: AppColors.canvas,
    surface: AppColors.pureWhite,
    subtle: AppColors.studioGray,
    hairline: AppColors.hairline,
    ink: AppColors.ink,
    onInk: AppColors.pureWhite,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    floatingBg: Colors.white.withValues(alpha: 0.92),
  );

  static final dark = SimmenPalette(
    isDark: true,
    canvas: AppColors.darkCanvas,
    surface: AppColors.darkSurface,
    subtle: AppColors.darkElevated,
    hairline: AppColors.darkHairline,
    ink: AppColors.darkInk,
    onInk: AppColors.darkOnInk,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    floatingBg: const Color(0xFF1F1F24).withValues(alpha: 0.92),
  );
}

extension SimmenColorsContext on BuildContext {
  SimmenPalette get colors => Theme.of(this).brightness == Brightness.dark
      ? SimmenPalette.dark
      : SimmenPalette.light;
}
