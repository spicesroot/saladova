import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/website_app_store.dart';
import 'website_store_badge_button.dart';

/// Promotional Offer Banner rendered immediately ABOVE [WebsiteHomepageGreenBrandSignature]
/// near the bottom of the Customer Website.
/// Uses the uploaded `cta-offer.jpg` background artwork directly without dark overlays,
/// arranging editable promotional content and separate Android/iOS buttons in the clean upper area.
class WebsitePromotionalBannerSection extends StatelessWidget {
  const WebsitePromotionalBannerSection({super.key});

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final banners = store.promotionalBanners.where((b) {
          if (b['isActive'] == false) return false;
          final placement = (b['placement'] ?? 'ABOVE_BOTTOM_BRANDING')
              .toString()
              .trim()
              .toUpperCase();
          return placement == 'ABOVE_BOTTOM_BRANDING';
        }).toList();

        if (banners.isEmpty) return const SizedBox.shrink();

        final width = MediaQuery.sizeOf(context).width;
        final isDesktop = width >= 960;
        final isTablet = width >= 640 && width < 960;
        final horizontalPad = isDesktop ? 64.0 : (isTablet ? 28.0 : 16.0);

        return Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            isDesktop ? 28 : 20,
            horizontalPad,
            0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                children: [
                  for (var i = 0; i < banners.length; i++) ...[
                    if (i > 0) const SizedBox(height: 18),
                    _PromotionalBannerCard(
                      banner: banners[i],
                      isDesktop: isDesktop,
                      isTablet: isTablet,
                      isCouponValid: store.isPromotionalCouponValid(
                        (banners[i]['couponCode'] ?? '').toString(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PromotionalBannerCard extends StatelessWidget {
  final Map<String, dynamic> banner;
  final bool isDesktop;
  final bool isTablet;
  final bool isCouponValid;

  const _PromotionalBannerCard({
    required this.banner,
    required this.isDesktop,
    required this.isTablet,
    required this.isCouponValid,
  });

  Widget _buildBackground(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        trimmed,
        fit: BoxFit.fitWidth,
        alignment: Alignment.bottomCenter,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/images/website/cta-offer.jpg',
          fit: BoxFit.fitWidth,
          alignment: Alignment.bottomCenter,
        ),
      );
    }
    final assetPath = trimmed.isNotEmpty
        ? trimmed
        : 'assets/images/website/cta-offer.jpg';
    return Image.asset(
      assetPath,
      fit: BoxFit.fitWidth,
      alignment: Alignment.bottomCenter,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }

  Future<void> _launchStore(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildHeadline(String headline) {
    final match =
        RegExp(r'(\d+\s*%\s*OFF!?)', caseSensitive: false).firstMatch(headline);
    final baseStyle = TextStyle(
      fontFamily: 'Poppins',
      fontSize: isDesktop ? 34 : (isTablet ? 26 : 21),
      fontWeight: FontWeight.w900,
      height: 1.18,
      letterSpacing: -0.3,
      color: const Color(0xFF272139),
    );

    if (match == null) {
      return Text(headline, textAlign: TextAlign.center, style: baseStyle);
    }

    final before = headline.substring(0, match.start);
    final highlight = headline.substring(match.start, match.end);
    final after = headline.substring(match.end);

    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: baseStyle,
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          TextSpan(
            text: highlight,
            style: baseStyle.copyWith(color: AppColors.coral),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final badgeLabel =
        (banner['badgeLabel'] ?? 'APP EXCLUSIVE OFFER').toString().trim();
    final headline = (banner['headline'] ?? '').toString().trim();
    final description = (banner['description'] ?? '').toString().trim();
    final couponCode =
        (banner['couponCode'] ?? '').toString().trim().toUpperCase();
    final bgUrl = (banner['backgroundImageUrl'] ?? '').toString().trim();

    final androidLabel =
        (banner['androidButtonLabel'] ?? 'Download for Android')
            .toString()
            .trim();
    final androidUrl = (banner['androidUrl'] ?? '').toString().trim();
    final iosLabel =
        (banner['iosButtonLabel'] ?? 'Download for iOS').toString().trim();
    final iosUrl = (banner['iosUrl'] ?? '').toString().trim();

    final showCoupon = couponCode.isNotEmpty && isCouponValid;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandPurple.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildBackground(bgUrl),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                isDesktop ? 48 : (isTablet ? 28 : 18),
                isDesktop ? 42 : 30,
                isDesktop ? 48 : (isTablet ? 28 : 18),
                isDesktop ? 235 : (isTablet ? 175 : 120),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (badgeLabel.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDesktop) ...[
                            Container(
                              width: 56,
                              height: 1.5,
                              color: AppColors.limeDark,
                            ),
                            const SizedBox(width: 14),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.electricLime,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              badgeLabel.toUpperCase(),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                                color: AppColors.brandPurple,
                              ),
                            ),
                          ),
                          if (isDesktop) ...[
                            const SizedBox(width: 14),
                            Container(
                              width: 56,
                              height: 1.5,
                              color: AppColors.limeDark,
                            ),
                          ],
                        ],
                      ),
                    if (headline.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildHeadline(headline),
                    ],
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: isDesktop ? 15 : 13.5,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (showCoupon) ...[
                          Container(
                            padding: const EdgeInsets.fromLTRB(14, 5, 5, 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: AppColors.brandPurple
                                    .withValues(alpha: 0.45),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'USE CODE:',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: AppColors.brandPurple,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.electricLime,
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: Text(
                                    couponCode,
                                    style: const TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                      color: AppColors.brandPurple,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isDesktop)
                            Container(
                              width: 1,
                              height: 30,
                              color: AppColors.borderSubtle,
                            ),
                        ],
                        WebsiteStoreBadgeButton(
                          eyebrow: 'GET IT ON',
                          storeName: 'Google Play',
                          tooltip: androidLabel,
                          isGooglePlay: true,
                          isEnabled: androidUrl.isNotEmpty,
                          onTap: androidUrl.isEmpty
                              ? null
                              : () => _launchStore(androidUrl),
                        ),
                        WebsiteStoreBadgeButton(
                          eyebrow: 'Download on the',
                          storeName: 'App Store',
                          tooltip: iosLabel,
                          isGooglePlay: false,
                          isEnabled: iosUrl.isNotEmpty,
                          onTap:
                              iosUrl.isEmpty ? null : () => _launchStore(iosUrl),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
