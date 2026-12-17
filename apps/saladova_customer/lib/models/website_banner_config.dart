import 'package:flutter/material.dart';

/// Semantic navigation/action target for Website hero campaign slides.
/// Structured cleanly so a future Admin CMS response can bind actions dynamically.
enum WebsiteHeroActionType {
  orderSalads,
  orderBeverages,
  shopNaturalProducts,
  buildYourOwnSalad,
  exploreSubscriptions,
  exploreCatalog,
  specialOffers,
}

/// Website-only hero banner model kept independent from Mobile App hero data
/// so future Admin CMS updates can manage Website banners, captions, order, and
/// visibility without affecting Android or iOS App hero banners.
class WebsiteHeroBannerItem {
  final String id;
  final String slotKey;
  final String imagePath;
  final Alignment imageAlignment;
  final String eyebrow;
  final String headline;
  final String subline;
  final String ctaLabel;
  final WebsiteHeroActionType actionType;
  final int displayOrder;
  final bool isVisible;

  const WebsiteHeroBannerItem({
    required this.id,
    required this.slotKey,
    required this.imagePath,
    required this.imageAlignment,
    required this.eyebrow,
    required this.headline,
    required this.subline,
    required this.ctaLabel,
    required this.actionType,
    required this.displayOrder,
    this.isVisible = true,
  });

  factory WebsiteHeroBannerItem.fromJson(Map<String, dynamic> json) {
    final actionRaw = (json['actionType'] ?? 'orderSalads').toString();
    final action = WebsiteHeroActionType.values.firstWhere(
      (e) => e.name == actionRaw,
      orElse: () => WebsiteHeroActionType.orderSalads,
    );
    return WebsiteHeroBannerItem(
      id: (json['id'] ?? '').toString(),
      slotKey: (json['slotKey'] ?? 'website.hero.banner').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      imageAlignment: _parseAlignment(json['imageAlignment']?.toString()),
      eyebrow: (json['eyebrow'] ?? '').toString(),
      headline: (json['headline'] ?? '').toString(),
      subline: (json['subline'] ?? '').toString(),
      ctaLabel: (json['ctaLabel'] ?? 'Explore').toString(),
      actionType: action,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }

  static Alignment _parseAlignment(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'center') return Alignment.center;
    final parts = raw.split(',');
    if (parts.length == 2) {
      final x = double.tryParse(parts[0].trim());
      final y = double.tryParse(parts[1].trim());
      if (x != null && y != null) return Alignment(x, y);
    }
    return Alignment.center;
  }
}

/// Dedicated Website hero banner registry pointing exclusively to `/website/banner1..4.jpg`.
class WebsiteHeroBanners {
  WebsiteHeroBanners._();

  static const List<WebsiteHeroBannerItem> defaults = [
    WebsiteHeroBannerItem(
      id: 'web-banner-1',
      slotKey: 'website.hero.banner_1',
      imagePath: 'assets/images/website/banner1.jpg', // 2000x1333 (3:2)
      imageAlignment: Alignment.center,
      eyebrow: 'FRESH SALADS & NUTRIENT BOWLS',
      headline: 'EAT FRESH.\nLIVE BOLD.',
      subline: 'Superfood salads & nutrient-dense bowls crafted daily.',
      ctaLabel: 'Order Salads',
      actionType: WebsiteHeroActionType.orderSalads,
      displayOrder: 1,
    ),
    WebsiteHeroBannerItem(
      id: 'web-banner-2',
      slotKey: 'website.hero.banner_2',
      imagePath: 'assets/images/website/banner2.jpg', // 2000x1121 (~16:9)
      imageAlignment: Alignment(0.18, 0.0),
      eyebrow: 'ORGANIC HYDRO-FRESH GREENS',
      headline: 'HYDRO-FRESH\nGREENS.',
      subline: '100% whole organic leaves harvested for everyday wellness.',
      ctaLabel: 'Explore Salads',
      actionType: WebsiteHeroActionType.orderSalads,
      displayOrder: 2,
    ),
    WebsiteHeroBannerItem(
      id: 'web-banner-3',
      slotKey: 'website.hero.banner_3',
      imagePath: 'assets/images/website/banner3.jpg', // 2000x1000 (2:1)
      imageAlignment: Alignment(0.15, 0.35),
      eyebrow: 'FRESH HERBAL ELIXIRS',
      headline: 'COLD-PRESSED\n& CLEAN.',
      subline: 'Fresh herbal elixirs, green smoothies & whole-food fuel.',
      ctaLabel: 'Order Beverages',
      actionType: WebsiteHeroActionType.orderBeverages,
      displayOrder: 3,
    ),
    WebsiteHeroBannerItem(
      id: 'web-banner-4',
      slotKey: 'website.hero.banner_4',
      imagePath: 'assets/images/website/banner4.jpg', // 2000x1335 (3:2)
      imageAlignment: Alignment.center,
      eyebrow: 'PURE & ARTISANAL PANTRY',
      headline: '100% PURE &\nARTISANAL.',
      subline: 'Cold-pressed oils, craft vinegars & pure natural pantry staples.',
      ctaLabel: 'Shop Natural',
      actionType: WebsiteHeroActionType.shopNaturalProducts,
      displayOrder: 4,
    ),
  ];

  static const List<WebsiteHeroBannerItem> mobileDefaults = [
    WebsiteHeroBannerItem(
      id: 'mobile-banner-1',
      slotKey: 'mobile.hero.banner_1',
      imagePath: 'assets/images/hero/104189.jpg',
      imageAlignment: Alignment.center,
      eyebrow: 'ORGANIC HYDRO FRESH • PURE WHITE CANVAS',
      headline: 'EAT FRESH.\nLIVE BOLD.',
      subline: 'Superfood salads & nutrient-dense bowls crafted daily.',
      ctaLabel: 'Order Salads',
      actionType: WebsiteHeroActionType.orderSalads,
      displayOrder: 1,
    ),
    WebsiteHeroBannerItem(
      id: 'mobile-banner-2',
      slotKey: 'mobile.hero.banner_2',
      imagePath: 'assets/images/hero/124383.jpg',
      imageAlignment: Alignment.center,
      eyebrow: 'ARTISANAL PROTEIN • 29.5G PROTEIN',
      headline: 'FUEL YOUR\nBODY RIGHT.',
      subline: '100% whole ingredients. Zero artificial compromises.',
      ctaLabel: 'Order Now',
      actionType: WebsiteHeroActionType.orderSalads,
      displayOrder: 2,
    ),
    WebsiteHeroBannerItem(
      id: 'mobile-banner-3',
      slotKey: 'mobile.hero.banner_3',
      imagePath: 'assets/images/hero/124435.jpg',
      imageAlignment: Alignment.center,
      eyebrow: 'HABIT-FORMING WELLNESS • PREPAID PLANS',
      headline: 'CHEF-CRAFTED\nDAILY MEALS.',
      subline: 'Prepaid healthy meal subscriptions delivered to your door.',
      ctaLabel: 'Explore Plans',
      actionType: WebsiteHeroActionType.exploreSubscriptions,
      displayOrder: 3,
    ),
    WebsiteHeroBannerItem(
      id: 'mobile-banner-4',
      slotKey: 'mobile.hero.banner_4',
      imagePath: 'assets/images/hero/87600.jpg',
      imageAlignment: Alignment.center,
      eyebrow: 'FROM OUR PARENT BRAND: SPICES ROOTS',
      headline: 'FROM SOIL\nTO SPOON.',
      subline: 'Single-origin living vinegars and artisanal natural pantry.',
      ctaLabel: 'Shop Natural Products',
      actionType: WebsiteHeroActionType.shopNaturalProducts,
      displayOrder: 4,
    ),
  ];
}
