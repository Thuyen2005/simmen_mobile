import 'package:flutter/material.dart';

/// Khối Shimmer Skeleton viết bằng thuần Flutter giúp thay thế vòng xoay thô khi tải dữ liệu
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = _controller.value * 2 - 1;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? BorderRadius.circular(2),
            gradient: LinearGradient(
              begin: Alignment(-1.0 + slide, -0.2),
              end: Alignment(1.0 + slide, 0.2),
              colors: Theme.of(context).brightness == Brightness.dark
                  ? const [
                      Color(0xFF1F1F24),
                      Color(0xFF2B2B31),
                      Color(0xFF1F1F24),
                    ]
                  : const [
                      Color(0xFFEFEFED),
                      Color(0xFFF8F8F6),
                      Color(0xFFEFEFED),
                    ],
            ),
          ),
        );
      },
    );
  }
}

/// Lưới Skeleton 2 cột mô phỏng chính xác ProductCard tỷ lệ 3:4
class ProductGridSkeleton extends StatelessWidget {
  final int itemCount;
  final bool shrinkWrap;

  const ProductGridSkeleton({
    super.key,
    this.itemCount = 6,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 22,
        crossAxisSpacing: 12,
        childAspectRatio: 0.56,
      ),
      itemCount: itemCount,
      itemBuilder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(child: ShimmerBox()),
            const SizedBox(height: 8),
            const ShimmerBox(width: double.infinity, height: 13),
            const SizedBox(height: 6),
            const ShimmerBox(width: 90, height: 13),
          ],
        );
      },
    );
  }
}
