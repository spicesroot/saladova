import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/website_section_config.dart';

/// Unified Website-only homepage Subscription banner occupying the exact combined
/// container width (`maxWidth: 1240`) and height previously shared by the two
/// campaign cards, with the old BYOS card replaced by the global floating CTA.
class WebsiteCampaignCardsSection extends StatelessWidget {
  final WebsiteCampaignCardsSectionConfig config;
  final ValueChanged<String> onNavigateRoute;

  const WebsiteCampaignCardsSection({
    super.key,
    this.config = WebsiteCampaignCardsSectionConfig.defaults,
    required this.onNavigateRoute,
  });

  WebsiteCampaignCardConfig _resolveSubscriptionBanner() {
    final sourceCards = config.cards.isNotEmpty
        ? config.cards
        : WebsiteCampaignCardsSectionConfig.defaults.cards;
    final sub = sourceCards.where((c) =>
        c.isVisible &&
        (c.routeName == '/subscriptions' ||
            c.id.contains('subscription') ||
            c.slotKey.contains('subscription')));
    if (sub.isNotEmpty) return sub.first;
    return WebsiteCampaignCardsSectionConfig.defaults.cards.first;
  }

  @override
  Widget build(BuildContext context) {
    if (!config.isVisible) return const SizedBox.shrink();

    final card = _resolveSubscriptionBanner();
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 720 && width < 1024;

    final horizontalPad = isDesktop ? 64.0 : (isTablet ? 36.0 : 20.0);
    final verticalPad = isDesktop ? 84.0 : (isTablet ? 64.0 : 48.0);
    final bannerHeight = isDesktop ? 510.0 : (isTablet ? 450.0 : 430.0);

    return Container(
      width: double.infinity,
      color: config.backgroundColor,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: verticalPad,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: config.maxContentWidth),
          child: _UnifiedSubscriptionBanner(
            card: card,
            height: bannerHeight,
            width: width,
            isDesktop: isDesktop,
            onTap: () {
              final target = card.routeName.trim();
              final safeRoute = (target.isEmpty ||
                      target == '/subscriptions' ||
                      target == '/build-your-own-salad')
                  ? '/natural-products'
                  : target;
              onNavigateRoute(safeRoute);
            },
          ),
        ),
      ),
    );
  }
}

class _UnifiedSubscriptionBanner extends StatefulWidget {
  final WebsiteCampaignCardConfig card;
  final double height;
  final double width;
  final bool isDesktop;
  final VoidCallback onTap;

  const _UnifiedSubscriptionBanner({
    required this.card,
    required this.height,
    required this.width,
    required this.isDesktop,
    required this.onTap,
  });

  @override
  State<_UnifiedSubscriptionBanner> createState() =>
      _UnifiedSubscriptionBannerState();
}

class _UnifiedSubscriptionBannerState extends State<_UnifiedSubscriptionBanner> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final width = widget.width;
    final isDesktop = widget.isDesktop;

    final eyebrowSize = (width * 0.01).clamp(11.5, 13.5);
    final headlineSize = isDesktop
        ? (width * 0.032).clamp(34.0, 46.0)
        : (width >= 720
            ? (width * 0.038).clamp(28.0, 34.0)
            : (width * 0.068).clamp(24.0, 30.0));
    final descSize = isDesktop
        ? (width * 0.0125).clamp(15.5, 18.0)
        : (width >= 720 ? 15.0 : 14.5);
    final ctaFontSize = isDesktop ? 15.0 : 14.0;

    const limeAccent = Color(0xFFAFDB0D);
    final bannerRadius = BorderRadius.circular(24);
    final tapScale = disableMotion ? 1.0 : (_pressed ? 0.99 : 1.0);
    final imageHoverScale = disableMotion ? 1.0 : (_hovered ? 1.03 : 1.0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: tapScale,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: widget.height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF1A0D26),
              borderRadius: bannerRadius,
              border: Border.all(
                color: _hovered
                    ? AppColors.selectedBorder
                    : AppColors.borderSubtle,
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF272139)
                      .withValues(alpha: _hovered ? 0.16 : 0.09),
                  blurRadius: _hovered ? 36 : 22,
                  offset: Offset(0, _hovered ? 14 : 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: bannerRadius,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Unified Subscription photography with subtle desktop hover zoom
                  AnimatedScale(
                    scale: imageHoverScale,
                    duration: const Duration(milliseconds: 360),
                    curve: Curves.easeOutCubic,
                    child: SaladovaImage(
                      path: widget.card.backgroundImagePath,
                      fit: BoxFit.cover,
                      alignment: isDesktop
                          ? const Alignment(0.35, -0.18)
                          : widget.card.imageAlignment,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),

                  // 2. Editorial left-to-right & bottom scrim keeping right photography bright
                  //    and copy crisply readable across desktop and tablet/mobile widths
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: isDesktop
                              ? Alignment.centerLeft
                              : Alignment.topCenter,
                          end: isDesktop
                              ? Alignment.centerRight
                              : Alignment.bottomCenter,
                          colors: isDesktop
                              ? [
                                  const Color(0xFF1A0A24).withValues(alpha: 0.90),
                                  const Color(0xFF1A0A24).withValues(alpha: 0.68),
                                  const Color(0xFF1A0A24).withValues(alpha: 0.18),
                                ]
                              : [
                                  Colors.transparent,
                                  const Color(0xFF1A0A24).withValues(alpha: 0.48),
                                  const Color(0xFF1A0A24).withValues(alpha: 0.90),
                                ],
                          stops: isDesktop
                              ? const [0.0, 0.50, 1.0]
                              : const [0.18, 0.52, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // 3. Banner copy & SUBSCRIBE NOW CTA
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 56.0 : 28.0,
                      vertical: isDesktop ? 48.0 : 28.0,
                    ),
                    child: Align(
                      alignment: isDesktop
                          ? Alignment.centerLeft
                          : Alignment.bottomLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isDesktop ? 610 : 480,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.card.eyebrow.isNotEmpty) ...[
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 26,
                                    height: 2.5,
                                    color: limeAccent,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      widget.card.eyebrow,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: eyebrowSize,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.7,
                                        color: limeAccent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isDesktop ? 16 : 12),
                            ],
                            Text.rich(
                              TextSpan(
                                text: 'SUBSCRIBE TO A\n',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: headlineSize,
                                  fontWeight: FontWeight.w900,
                                  height: 1.05,
                                  letterSpacing: isDesktop ? -1.1 : -0.7,
                                  color: AppColors.pureWhite,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withValues(alpha: 0.42),
                                      blurRadius: 14,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                children: [
                                  TextSpan(
                                    text: 'HEALTHIER LIFESTYLE',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: headlineSize,
                                      fontWeight: FontWeight.w900,
                                      height: 1.05,
                                      letterSpacing: isDesktop ? -1.1 : -0.7,
                                      color: limeAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: isDesktop ? 16 : 12),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 490),
                              child: Text(
                                widget.card.description.isNotEmpty
                                    ? widget.card.description
                                    : 'Fresh meals. Flexible plans. A healthier everyday routine.',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: descSize,
                                  fontWeight: FontWeight.w500,
                                  height: 1.5,
                                  color: AppColors.pureWhite.withValues(alpha: 0.94),
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withValues(alpha: 0.40),
                                      blurRadius: 8,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: isDesktop ? 28 : 22),
                            ElevatedButton(
                              onPressed: widget.onTap,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _hovered
                                    ? AppColors.coralDark
                                    : AppColors.coral,
                                foregroundColor: AppColors.pureWhite,
                                elevation: 0,
                                minimumSize: Size(
                                  isDesktop ? 226 : 194,
                                  isDesktop ? 56 : 50,
                                ),
                                padding: EdgeInsets.symmetric(
                                  horizontal: isDesktop ? 30 : 22,
                                  vertical: isDesktop ? 16 : 14,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'SUBSCRIBE NOW',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: ctaFontSize,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                      color: AppColors.pureWhite,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 18,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
