import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/website_banner_config.dart';

/// Full-width, full-viewport photographic Website Hero Carousel.
/// Strictly separate from the Mobile App hero layout and assets.
class WebsiteHeroCarousel extends StatefulWidget {
  final List<WebsiteHeroBannerItem> banners;
  final ValueChanged<WebsiteHeroActionType> onBannerAction;
  final bool enableAutoPlay;

  const WebsiteHeroCarousel({
    super.key,
    this.banners = WebsiteHeroBanners.defaults,
    required this.onBannerAction,
    this.enableAutoPlay = true,
  });

  @override
  State<WebsiteHeroCarousel> createState() => _WebsiteHeroCarouselState();
}

class _WebsiteHeroCarouselState extends State<WebsiteHeroCarousel> {
  late final PageController _pageController;
  Timer? _autoPlayTimer;
  int _currentIndex = 0;
  bool _precachedInitial = false;

  List<WebsiteHeroBannerItem> get _visibleBanners {
    final active = widget.banners.where((b) => b.isVisible).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return active.isNotEmpty ? active : WebsiteHeroBanners.defaults;
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoPlay();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precachedInitial) {
      _precachedInitial = true;
      final slides = _visibleBanners;
      if (slides.isNotEmpty &&
          !slides.first.imagePath.startsWith('http://') &&
          !slides.first.imagePath.startsWith('https://')) {
        precacheImage(AssetImage(slides.first.imagePath), context);
      }
    }
  }

  void _startAutoPlay() {
    _autoPlayTimer?.cancel();
    if (!widget.enableAutoPlay) return;
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final count = _visibleBanners.length;
      if (count <= 1) return;
      final next = (_currentIndex + 1) % count;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _goToIndex(int index) {
    if (!_pageController.hasClients) return;
    _autoPlayTimer?.cancel();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
    _startAutoPlay();
  }

  void _goToNextSlide() {
    final count = _visibleBanners.length;
    if (count <= 1) return;
    _goToIndex((_currentIndex + 1) % count);
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  double _resolveHeroHeight(BuildContext context) {
    final media = MediaQuery.of(context);
    final remaining = media.size.height - media.padding.top - 72.0;
    return math.max(460.0, remaining);
  }

  @override
  Widget build(BuildContext context) {
    final slides = _visibleBanners;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;
    final heroHeight = _resolveHeroHeight(context);
    final horizontalInset = isDesktop ? 88.0 : (isTablet ? 52.0 : 22.0);
    final activeSlide = slides[_currentIndex.clamp(0, slides.length - 1)];

    final eyebrowSize = isDesktop ? 16.5 : (isTablet ? 14.5 : 12.5);
    final headlineSize = isDesktop ? 76.0 : (isTablet ? 54.0 : 38.0);
    final descriptionSize = isDesktop ? 22.0 : (isTablet ? 18.0 : 15.0);
    final ctaFontSize = isDesktop ? 18.0 : (isTablet ? 16.0 : 14.5);
    final ctaMinSize = isDesktop
        ? const Size(248, 76)
        : (isTablet ? const Size(216, 70) : const Size(188, 64));
    final ctaPadding = isDesktop
        ? const EdgeInsets.symmetric(horizontal: 36, vertical: 26)
        : (isTablet
            ? const EdgeInsets.symmetric(horizontal: 28, vertical: 23)
            : const EdgeInsets.symmetric(horizontal: 24, vertical: 20));
    final arrowDiameter = isDesktop ? 68.0 : (isTablet ? 64.0 : 56.0);
    final arrowIconSize = isDesktop ? 28.0 : (isTablet ? 26.0 : 22.0);
    final navBottomOffset = isDesktop ? 34.0 : (isTablet ? 26.0 : 22.0);
    final arrowBorderColor = AppColors.pureWhite.withValues(alpha: 0.65);
    final arrowIconColor = AppColors.pureWhite.withValues(alpha: 0.65);

    return SizedBox(
      width: double.infinity,
      height: heroHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Edge-to-edge swipeable photographic slides
          PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: (index) => setState(() => _currentIndex = index),
            itemBuilder: (context, index) {
              final slide = slides[index];
              return Stack(
                fit: StackFit.expand,
                children: [
                  SaladovaImage(
                    path: slide.imagePath,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                    alignment: slide.imageAlignment,
                    placeholder: const _HeroBackdropFallback(),
                    errorWidget: const _HeroBackdropFallback(),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.black.withValues(alpha: 0.56),
                            Colors.black.withValues(alpha: 0.24),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.52, 0.88],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // 2. Unified vertically centered Hero composition:
          // Category label -> Headline -> Description -> Enlarged CTA -> Transparent Outlined Arrow + Pagination Row
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalInset),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ...previousChildren,
                    if (currentChild != null) currentChild,
                  ],
                ),
                child: Column(
                  key: ValueKey<String>(activeSlide.id),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (activeSlide.eyebrow.isNotEmpty) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: isDesktop ? 30 : 22,
                            height: 2.5,
                            color: const Color(0xFFAFDB0D),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              activeSlide.eyebrow,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: eyebrowSize,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.6,
                                color: const Color(0xFFAFDB0D),
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 8,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: isDesktop ? 16 : 12),
                    ],

                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktop ? 760 : (isTablet ? 560 : 340),
                      ),
                      child: Text(
                        activeSlide.headline,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: headlineSize,
                          fontWeight: FontWeight.w900,
                          height: 0.98,
                          letterSpacing: isDesktop ? -1.6 : (isTablet ? -1.1 : -0.8),
                          color: AppColors.pureWhite,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 16,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: isDesktop ? 20 : 14),

                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktop ? 590 : (isTablet ? 460 : 320),
                      ),
                      child: Text(
                        activeSlide.subline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: descriptionSize,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                          color: AppColors.pureWhite.withValues(alpha: 0.95),
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.48),
                              blurRadius: 10,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: isDesktop ? 30 : (isTablet ? 24 : 18)),

                    ElevatedButton(
                      onPressed: () =>
                          widget.onBannerAction(activeSlide.actionType),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.coral,
                        foregroundColor: AppColors.pureWhite,
                        elevation: 0,
                        minimumSize: ctaMinSize,
                        padding: ctaPadding,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            activeSlide.ctaLabel,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: ctaFontSize,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: isDesktop ? 20 : 18,
                            color: AppColors.pureWhite,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 3. Unified bottom navigation row lowered near the bottom of the Hero:
          // Left -> transparent white-outlined arrow (~78% opacity)
          // Right -> white pagination indicators
          if (slides.length > 1)
            Positioned(
              left: horizontalInset,
              right: horizontalInset,
              bottom: navBottomOffset,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Semantics(
                    button: true,
                    label: 'Next banner',
                    child: Tooltip(
                      message: 'Next banner',
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: _goToNextSlide,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: arrowDiameter,
                            height: arrowDiameter,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.transparent,
                              border: Border.all(
                                color: arrowBorderColor,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: arrowIconSize,
                              color: arrowIconColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(slides.length, (idx) {
                      final active = idx == _currentIndex;
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => _goToIndex(idx),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: active ? 32 : 8,
                              height: 6,
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.pureWhite
                                    : AppColors.pureWhite
                                        .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroBackdropFallback extends StatelessWidget {
  const _HeroBackdropFallback();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF1E1329),
              Color(0xFF2D1940),
              Color(0xFF1A2518),
            ],
          ),
        ),
      ),
    );
  }
}
