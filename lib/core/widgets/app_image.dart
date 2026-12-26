import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';

/// Widget hiển thị ảnh sản phẩm/banner sạch sẽ, hỗ trợ asset nội bộ và URL mạng
class AppImage extends StatelessWidget {
  /// Cho phép thay thế trình dựng ảnh mạng khi chạy widget test
  static Widget Function(
    BuildContext context,
    String url,
    double? width,
    double? height,
    BoxFit fit,
  )? networkImageBuilder;

  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const AppImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final clean = path.trim();
    final Widget imageWidget;

    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      if (networkImageBuilder != null) {
        imageWidget = networkImageBuilder!(context, clean, width, height, fit);
      } else {
        imageWidget = CachedNetworkImage(
          imageUrl: clean,
          width: width,
          height: height,
          fit: fit,
          placeholder: (context, url) => Container(
            width: width,
            height: height,
            color: context.colors.subtle,
          ),
          errorWidget: (context, url, error) => Image.asset(
            'assets/images/products/default.jpg',
            width: width,
            height: height,
            fit: fit,
          ),
        );
      }
    } else {
      final assetPath = clean.isEmpty
          ? 'assets/images/products/default.jpg'
          : (clean.startsWith('assets/')
              ? clean
              : 'assets/images/products/${clean.split('/').last}');
      imageWidget = Image.asset(
        assetPath,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => Image.asset(
          'assets/images/products/default.jpg',
          width: width,
          height: height,
          fit: fit,
        ),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: imageWidget);
    }
    return imageWidget;
  }
}
