import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';

/// Biểu tượng hình học nguyên bản SIMMEN: khung may đo tối giản kết hợp cổ ve áo & chữ M
class SimmenMark extends StatelessWidget {
  final double size;
  final Color color;

  const SimmenMark({
    super.key,
    this.size = 22,
    this.color = AppColors.ink,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SimmenMarkPainter(color),
    );
  }
}

class _SimmenMarkPainter extends CustomPainter {
  final Color color;

  const _SimmenMarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeWidth = (w * 0.075).clamp(1.2, 2.8);
    final inset = strokeWidth / 2;

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    // Khung vuông kiến trúc mở cổ áo phía trên (0.28w .. 0.72w)
    final framePath = Path()
      ..moveTo(0.28 * w, inset)
      ..lineTo(inset, inset)
      ..lineTo(inset, h - inset)
      ..lineTo(w - inset, h - inset)
      ..lineTo(w - inset, inset)
      ..lineTo(0.72 * w, inset);
    canvas.drawPath(framePath, strokePaint);

    // Đường ve áo chữ V đối xứng tạo thành dáng chữ M may đo
    final lapelPath = Path()
      ..moveTo(0.28 * w, inset)
      ..lineTo(0.50 * w, 0.54 * h)
      ..lineTo(0.72 * w, inset);
    canvas.drawPath(lapelPath, strokePaint);

    // Đường nẹp đứng trung tâm
    canvas.drawLine(
      Offset(0.50 * w, 0.54 * h),
      Offset(0.50 * w, 0.86 * h),
      strokePaint,
    );

    // Điểm nút khuy tối giản
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(0.50 * w, 0.70 * h),
      (w * 0.048).clamp(0.9, 2.2),
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SimmenMarkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Logo thương hiệu SIMMEN nguyên bản: biểu tượng ve áo may đo + wordmark SIM (Bold) / MEN (Light)
class SimmenLogo extends StatelessWidget {
  final double fontSize;
  final Color color;
  final bool showMark;
  final bool stacked;
  final bool showSubtitle;

  const SimmenLogo({
    super.key,
    this.fontSize = 18,
    this.color = AppColors.ink,
    this.showMark = true,
    this.stacked = false,
    this.showSubtitle = false,
  });

  @override
  Widget build(BuildContext context) {
    final tracking = fontSize * 0.22;
    final wordmark = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'SIM',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: tracking,
              height: 1.0,
            ),
          ),
          TextSpan(
            text: 'MEN',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w300,
              color: color,
              letterSpacing: tracking,
              height: 1.0,
            ),
          ),
        ],
      ),
    );

    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showMark) ...[
            SimmenMark(size: fontSize * 1.9, color: color),
            const SizedBox(height: 16),
          ],
          wordmark,
          if (showSubtitle) ...[
            const SizedBox(height: 8),
            Text(
              'ESSENTIAL MENSWEAR',
              style: TextStyle(
                fontSize: (fontSize * 0.34).clamp(9.0, 12.0),
                fontWeight: FontWeight.w500,
                letterSpacing: 2.6,
                color: color.withValues(alpha: 0.65),
              ),
            ),
          ],
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showMark) ...[
          SimmenMark(size: fontSize * 1.15, color: color),
          SizedBox(width: fontSize * 0.45),
        ],
        wordmark,
      ],
    );
  }
}
