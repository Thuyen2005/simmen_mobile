import 'dart:async';
import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';

class _BannerSlide {
  final String image;
  final String eyebrow;
  final String title;
  final String subtitle;
  final String cta;
  final VoidCallback onTap;

  const _BannerSlide({
    required this.image,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.onTap,
  });
}

/// Carousel Banner 3 slide phong cách editorial menswear SIMMEN
class HeroCarousel extends StatefulWidget {
  final VoidCallback onExploreNew;
  final VoidCallback onExploreOuterwear;
  final VoidCallback onExploreTailoring;

  const HeroCarousel({
    super.key,
    required this.onExploreNew,
    required this.onExploreOuterwear,
    required this.onExploreTailoring,
  });

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    _autoTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_currentIndex + 1) % 3;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = [
      _BannerSlide(
        image: 'assets/images/banners/banner_01.jpg',
        eyebrow: 'SIMMEN LOOKBOOK 2026',
        title: 'NEW COLLECTION',
        subtitle: 'Tối giản, chuẩn phom và tinh tế trong từng đường cắt.',
        cta: 'KHÁM PHÁ NGAY',
        onTap: widget.onExploreNew,
      ),
      _BannerSlide(
        image: 'assets/images/banners/banner_02.jpg',
        eyebrow: 'TAILORED MENSWEAR',
        title: 'BLAZER & SUIT',
        subtitle: 'Chất liệu cao cấp cho phong thái lịch lãm mọi lúc.',
        cta: 'XEM BỘ SƯU TẬP',
        onTap: widget.onExploreOuterwear,
      ),
      _BannerSlide(
        image: 'assets/images/banners/banner_03.jpg',
        eyebrow: 'ESSENTIAL OFFICE',
        title: 'SMART FORMAL',
        subtitle: 'Sơ mi Oxford, Bamboo & Quần Tây Sidetab chuẩn mực.',
        cta: 'MUA SẮM NGAY',
        onTap: widget.onExploreTailoring,
      ),
    ];

    return SizedBox(
      height: 390,
      width: double.infinity,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: (idx) => setState(() => _currentIndex = idx),
            itemBuilder: (context, index) {
              final slide = slides[index];
              return GestureDetector(
                onTap: slide.onTap,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      slide.image,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.38, 1.0],
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.58),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 28,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slide.eyebrow,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            slide.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            slide.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 9,
                            ),
                            color: AppColors.pureWhite,
                            child: Text(
                              slide.cta,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          // Thanh chỉ báo slide tối giản ở góc dưới phải
          Positioned(
            right: 20,
            bottom: 14,
            child: Row(
              children: List.generate(slides.length, (idx) {
                final active = idx == _currentIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.only(left: 5),
                  width: active ? 20 : 8,
                  height: 2.5,
                  color: active
                      ? AppColors.pureWhite
                      : Colors.white.withValues(alpha: 0.45),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
