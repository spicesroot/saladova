import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/website_section_config.dart';

/// Full-screen Website-only Build Your Own Salad Campaign section.
/// Visual counterpart to WebsiteSubscriptionFeature with dedicated Website photography,
/// scroll-triggered gentle reveal, hover CTA interaction, and Admin CMS-ready config.
class WebsiteByosFeature extends StatefulWidget {
  final ScrollController scrollController;
  final WebsiteByosCampaignConfig config;
  final VoidCallback onBuildTap;

  const WebsiteByosFeature({
    super.key,
    required this.scrollController,
    this.config = WebsiteByosCampaignConfig.defaults,
    required this.onBuildTap,
  });

  @override
  State<WebsiteByosFeature> createState() => _WebsiteByosFeatureState();
}

class _WebsiteByosFeatureState extends State<WebsiteByosFeature>
    with SingleTickerProviderStateMixin {
  final GlobalKey _sectionKey = GlobalKey();
  late final AnimationController _revealController;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _imageFade;
  late final Animation<double> _imageScale;
  bool _hasRevealed = false;
  bool _ctaHovered = false;
  double _parallaxBias = 0.0;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _textFade = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.08, 1.0, curve: Curves.easeOutCubic),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.07),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.08, 1.0, curve: Curves.easeOutCubic),
    ));
    _imageFade = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.0, 0.85, curve: Curves.easeOut),
    );
    _imageScale = Tween<double>(
      begin: 1.04,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _revealController,
      curve: Curves.easeOutCubic,
    ));

    widget.scrollController.addListener(_evaluateVisibility);
    WidgetsBinding.instance.addPostFrameCallback((_) => _evaluateVisibility());
  }

  void _evaluateVisibility() {
    if (!mounted) return;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      if (!_hasRevealed) {
        _hasRevealed = true;
        _revealController.value = 1.0;
      }
      if (_parallaxBias != 0.0) {
        setState(() => _parallaxBias = 0.0);
      }
      return;
    }

    final ctx = _sectionKey.currentContext;
    if (ctx == null) return;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return;

    final viewportHeight = MediaQuery.sizeOf(context).height;
    final offsetTop = renderObj.localToGlobal(Offset.zero).dy;
    final boxHeight = renderObj.size.height;

    if (!_hasRevealed && offsetTop < viewportHeight * 0.88) {
      _hasRevealed = true;
      _revealController.forward();
    }

    if (offsetTop + boxHeight > 0 && offsetTop < viewportHeight) {
      final centerProgress =
          ((offsetTop + boxHeight / 2) / viewportHeight - 0.5).clamp(-1.0, 1.0);
      final nextBias = -centerProgress * 0.07;
      if ((nextBias - _parallaxBias).abs() > 0.005) {
        setState(() => _parallaxBias = nextBias);
      }
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_evaluateVisibility);
    _revealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.config.isVisible) return const SizedBox.shrink();

    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final sectionHeight =
        math.max(580.0, media.size.height - media.padding.top - 72.0);
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;
    final horizontalPad = isDesktop ? 88.0 : (isTablet ? 48.0 : 24.0);

    final effectiveTextFade = (disableMotion || _hasRevealed)
        ? _textFade
        : const AlwaysStoppedAnimation(1.0);
    final effectiveTextSlide = (disableMotion || _hasRevealed)
        ? _textSlide
        : const AlwaysStoppedAnimation(Offset.zero);
    final effectiveImageFade = (disableMotion || _hasRevealed)
        ? _imageFade
        : const AlwaysStoppedAnimation(1.0);
    final effectiveImageScale = (disableMotion || _hasRevealed)
        ? _imageScale
        : const AlwaysStoppedAnimation(1.0);

    final eyebrowSize = (width * 0.011).clamp(12.0, 15.5);
    final headlineSize = (width * 0.048).clamp(36.0, 72.0);
    final descSize = (width * 0.014).clamp(15.5, 21.0);
    final ctaFontSize = (width * 0.013).clamp(15.0, 18.0);
    final overlayStrength = widget.config.overlayStrength;

    return Container(
      key: _sectionKey,
      width: double.infinity,
      height: sectionHeight,
      color: widget.config.backgroundColor,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Dominant full-bleed BYOS photography with subtle scroll reveal & parallax
            FadeTransition(
              opacity: effectiveImageFade,
              child: ScaleTransition(
                scale: effectiveImageScale,
                child: Transform.scale(
                  scale: disableMotion ? 1.0 : 1.07,
                  child: Image.asset(
                    widget.config.backgroundImagePath,
                    fit: BoxFit.cover,
                    alignment: Alignment(
                      isDesktop
                          ? widget.config.imageAlignment.x
                          : 0.35,
                      disableMotion ? 0.0 : _parallaxBias,
                    ),
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ),
            ),

            // 2. Subtle atmospheric overlay only for readability, preserving bright greens & lavender accents
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      const Color(0xFF14111D)
                          .withValues(alpha: overlayStrength + 0.20),
                      const Color(0xFF14111D)
                          .withValues(alpha: overlayStrength * 0.65),
                      const Color(0xFF14111D).withValues(alpha: 0.08),
                    ],
                    stops: const [0.0, 0.48, 1.0],
                  ),
                ),
              ),
            ),

            // 3. Left-aligned editorial BYOS campaign typography & prominent coral CTA
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: isDesktop ? 64 : 44,
              ),
              child: Align(
                alignment: widget.config.textAlignment,
                child: FadeTransition(
                  opacity: effectiveTextFade,
                  child: SlideTransition(
                    position: effectiveTextSlide,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktop ? 640 : (isTablet ? 500 : 340),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.config.eyebrow.isNotEmpty) ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: isDesktop ? 30 : 22,
                                  height: 2.5,
                                  color: AppColors.coral,
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    widget.config.eyebrow,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: eyebrowSize,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.8,
                                      color: AppColors.coral,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: isDesktop ? 18 : 14),
                          ],

                          // Campaign Headline: YOUR SALAD. YOUR WAY.
                          Text.rich(
                            TextSpan(
                              text: '${widget.config.headlinePrefix}\n',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: headlineSize,
                                fontWeight: FontWeight.w900,
                                height: 1.02,
                                letterSpacing:
                                    isDesktop ? -1.4 : (isTablet ? -1.0 : -0.7),
                                color: AppColors.pureWhite,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 16,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              children: [
                                TextSpan(
                                  text: widget.config.headlineAccent,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: headlineSize,
                                    fontWeight: FontWeight.w900,
                                    height: 1.02,
                                    letterSpacing: isDesktop
                                        ? -1.4
                                        : (isTablet ? -1.0 : -0.7),
                                    color: AppColors.electricLime,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: isDesktop ? 22 : 16),

                          // Balanced smaller supporting copy
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: isDesktop ? 540 : 420,
                            ),
                            child: Text(
                              widget.config.description,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: descSize,
                                fontWeight: FontWeight.w400,
                                height: 1.55,
                                color: AppColors.pureWhite.withValues(alpha: 0.94),
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 10,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: isDesktop ? 36 : 28),

                          // Prominent Coral CTA with subtle hover treatment
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onEnter: (_) => setState(() => _ctaHovered = true),
                            onExit: (_) => setState(() => _ctaHovered = false),
                            child: AnimatedScale(
                              scale: (disableMotion || !_ctaHovered) ? 1.0 : 1.03,
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              child: ElevatedButton(
                                onPressed: widget.onBuildTap,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _ctaHovered
                                      ? AppColors.coralDark
                                      : AppColors.coral,
                                  foregroundColor: AppColors.pureWhite,
                                  elevation: 0,
                                  minimumSize: isDesktop
                                      ? const Size(264, 68)
                                      : (isTablet
                                          ? const Size(232, 60)
                                          : const Size(210, 54)),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isDesktop ? 36 : 28,
                                    vertical: isDesktop ? 22 : 18,
                                  ),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.config.ctaLabel,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: ctaFontSize,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                        color: AppColors.pureWhite,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 20,
                                      color: AppColors.pureWhite,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
