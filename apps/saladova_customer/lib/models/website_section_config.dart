import 'package:flutter/material.dart';

/// Destination types supported by Website Favorites items for future Admin CMS mapping.
enum WebsiteFavoriteDestination {
  freshFoodSalads,
  freshFoodBeverages,
  freshFoodSandwiches,
  freshFoodCategory,
  buildYourOwnSalad,
}

/// Future Admin CMS-ready category item model for Website Favorites.
class WebsiteFavoriteCategoryItemConfig {
  final String id;
  final String? categoryId;
  final String code;
  final String title;
  final String imagePath;
  final WebsiteFavoriteDestination destination;
  final int displayOrder;
  final bool isVisible;

  const WebsiteFavoriteCategoryItemConfig({
    required this.id,
    this.categoryId,
    required this.code,
    required this.title,
    required this.imagePath,
    required this.destination,
    required this.displayOrder,
    this.isVisible = true,
  });

  factory WebsiteFavoriteCategoryItemConfig.fromJson(Map<String, dynamic> json) {
    final destRaw = (json['destination'] ?? 'freshFoodCategory').toString();
    final destination = WebsiteFavoriteDestination.values.firstWhere(
      (e) => e.name == destRaw,
      orElse: () => WebsiteFavoriteDestination.freshFoodCategory,
    );
    final rawCatId = json['categoryId']?.toString().trim();
    return WebsiteFavoriteCategoryItemConfig(
      id: (json['id'] ?? '').toString(),
      categoryId: (rawCatId != null && rawCatId.isNotEmpty) ? rawCatId : null,
      code: (json['code'] ?? 'SALADS').toString(),
      title: (json['title'] ?? '').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      destination: destination,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }
}

/// Future Admin CMS-ready section-level configuration for Website "Choose Your Favorites".
/// Includes category ordering, image paths, titles, and peach/coral highlight token support.
class WebsiteFavoritesSectionConfig {
  final String eyebrow;
  final String heading;
  final String sharedHeadlinePrefix;
  final String sharedHeadlineHighlight;
  final String sharedHeadlineSuffix;
  final List<WebsiteFavoriteCategoryItemConfig> categories;
  final Color backgroundColor;
  final String? backgroundImagePath;
  final Alignment textAlignment;
  final double overlayStrength;
  final int displayOrder;
  final bool isVisible;

  const WebsiteFavoritesSectionConfig({
    required this.eyebrow,
    required this.heading,
    required this.sharedHeadlinePrefix,
    required this.sharedHeadlineHighlight,
    this.sharedHeadlineSuffix = '.',
    required this.categories,
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.backgroundImagePath,
    this.textAlignment = Alignment.center,
    this.overlayStrength = 0.0,
    this.displayOrder = 1,
    this.isVisible = true,
  });

  factory WebsiteFavoritesSectionConfig.fromJson(Map<String, dynamic> json) {
    final rawCats = (json['categories'] as List<dynamic>?) ?? const [];
    return WebsiteFavoritesSectionConfig(
      eyebrow: (json['eyebrow'] ?? 'CHOOSE YOUR').toString(),
      heading: (json['heading'] ?? 'FAVORITES').toString(),
      sharedHeadlinePrefix:
          (json['sharedHeadlinePrefix'] ?? 'FRESH CHOICES. BETTER ').toString(),
      sharedHeadlineHighlight:
          (json['sharedHeadlineHighlight'] ?? 'EVERY DAY').toString(),
      sharedHeadlineSuffix: (json['sharedHeadlineSuffix'] ?? '.').toString(),
      categories: rawCats
          .whereType<Map<String, dynamic>>()
          .map(WebsiteFavoriteCategoryItemConfig.fromJson)
          .toList(),
      backgroundImagePath: json['backgroundImagePath']?.toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 1,
      overlayStrength:
          ((json['overlayStrength'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 0.85),
      isVisible: json['isVisible'] != false,
    );
  }

  static const WebsiteFavoritesSectionConfig defaults =
      WebsiteFavoritesSectionConfig(
    eyebrow: 'CHOOSE YOUR',
    heading: 'FAVORITES',
    sharedHeadlinePrefix: 'FRESH CHOICES. BETTER ',
    sharedHeadlineHighlight: 'EVERY DAY',
    sharedHeadlineSuffix: '.',
    categories: [
      WebsiteFavoriteCategoryItemConfig(
        id: 'web-fav-salads',
        code: 'SALADS',
        title: 'Salads',
        imagePath: 'assets/images/categories/salad.jpg',
        destination: WebsiteFavoriteDestination.freshFoodSalads,
        displayOrder: 1,
      ),
      WebsiteFavoriteCategoryItemConfig(
        id: 'web-fav-beverages',
        code: 'BEVERAGES',
        title: 'Beverages',
        imagePath: 'assets/images/categories/beverages.jpg',
        destination: WebsiteFavoriteDestination.freshFoodBeverages,
        displayOrder: 2,
      ),
      WebsiteFavoriteCategoryItemConfig(
        id: 'web-fav-sandwiches',
        code: 'SANDWICHES',
        title: 'Artisanal Sandwiches',
        imagePath: 'assets/images/categories/cat_healthy_bowls.png',
        destination: WebsiteFavoriteDestination.freshFoodSandwiches,
        displayOrder: 3,
      ),
      WebsiteFavoriteCategoryItemConfig(
        id: 'web-fav-byos',
        code: 'BYOS',
        title: 'Build Your Own Salad',
        imagePath: 'assets/images/categories/byos.jpg',
        destination: WebsiteFavoriteDestination.buildYourOwnSalad,
        displayOrder: 4,
      ),
    ],
  );
}

/// Future Admin CMS-ready configuration for Website Subscription Campaign section.
class WebsiteSubscriptionCampaignConfig {
  final String eyebrow;
  final String headlinePrefix;
  final String headlineAccent;
  final String description;
  final String ctaLabel;
  final String ctaDestination;
  final String backgroundImagePath;
  final Color backgroundColor;
  final Alignment textAlignment;
  final Alignment imageAlignment;
  final double overlayStrength;
  final int displayOrder;
  final bool isVisible;

  const WebsiteSubscriptionCampaignConfig({
    required this.eyebrow,
    required this.headlinePrefix,
    required this.headlineAccent,
    required this.description,
    required this.ctaLabel,
    required this.ctaDestination,
    required this.backgroundImagePath,
    this.backgroundColor = const Color(0xFF1A0A24),
    this.textAlignment = Alignment.centerLeft,
    this.imageAlignment = const Alignment(0.25, 0.0),
    this.overlayStrength = 0.64,
    this.displayOrder = 2,
    this.isVisible = true,
  });

  factory WebsiteSubscriptionCampaignConfig.fromJson(Map<String, dynamic> json) {
    return WebsiteSubscriptionCampaignConfig(
      eyebrow: (json['eyebrow'] ?? 'PLANNED MEAL SUBSCRIPTIONS').toString(),
      headlinePrefix: (json['headlinePrefix'] ?? 'SUBSCRIBE TO A').toString(),
      headlineAccent:
          (json['headlineAccent'] ?? 'HEALTHIER LIFESTYLE').toString(),
      description: (json['description'] ??
              'Fresh meals. Flexible plans. A healthier everyday routine.')
          .toString(),
      ctaLabel: (json['ctaLabel'] ?? 'SUBSCRIBE NOW').toString(),
      ctaDestination: (json['ctaDestination'] ?? 'subscriptions').toString(),
      backgroundImagePath: (json['backgroundImagePath'] ??
              'assets/images/subscriptions/subscription_campaign_banner.png')
          .toString(),
      overlayStrength:
          ((json['overlayStrength'] as num?)?.toDouble() ?? 0.64).clamp(0.15, 0.85),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 2,
      isVisible: json['isVisible'] != false,
    );
  }

  static const WebsiteSubscriptionCampaignConfig defaults =
      WebsiteSubscriptionCampaignConfig(
    eyebrow: 'PLANNED MEAL SUBSCRIPTIONS',
    headlinePrefix: 'SUBSCRIBE TO A',
    headlineAccent: 'HEALTHIER LIFESTYLE',
    description: 'Fresh meals. Flexible plans. A healthier everyday routine.',
    ctaLabel: 'SUBSCRIBE NOW',
    ctaDestination: 'subscriptions',
    backgroundImagePath:
        'assets/images/subscriptions/subscription_campaign_banner.png',
  );
}

/// Future Admin CMS-ready configuration for Website Build Your Own Salad Campaign section.
class WebsiteByosCampaignConfig {
  final String eyebrow;
  final String headlinePrefix;
  final String headlineAccent;
  final String description;
  final String ctaLabel;
  final String ctaDestination;
  final String backgroundImagePath;
  final Color backgroundColor;
  final Alignment textAlignment;
  final Alignment imageAlignment;
  final double overlayStrength;
  final int displayOrder;
  final bool isVisible;

  const WebsiteByosCampaignConfig({
    required this.eyebrow,
    required this.headlinePrefix,
    required this.headlineAccent,
    required this.description,
    required this.ctaLabel,
    required this.ctaDestination,
    required this.backgroundImagePath,
    this.backgroundColor = const Color(0xFF15121F),
    this.textAlignment = Alignment.centerLeft,
    this.imageAlignment = const Alignment(0.20, 0.0),
    this.overlayStrength = 0.52,
    this.displayOrder = 3,
    this.isVisible = true,
  });

  factory WebsiteByosCampaignConfig.fromJson(Map<String, dynamic> json) {
    return WebsiteByosCampaignConfig(
      eyebrow: (json['eyebrow'] ?? 'CUSTOM SALAD STUDIO').toString(),
      headlinePrefix: (json['headlinePrefix'] ?? 'YOUR SALAD.').toString(),
      headlineAccent: (json['headlineAccent'] ?? 'YOUR WAY.').toString(),
      description: (json['description'] ??
              'Create your own perfect bowl with fresh ingredients, your favourite toppings, and delicious combinations.')
          .toString(),
      ctaLabel: (json['ctaLabel'] ?? 'BUILD YOUR SALAD').toString(),
      ctaDestination: (json['ctaDestination'] ?? 'byos').toString(),
      backgroundImagePath: (json['backgroundImagePath'] ??
              'assets/images/products/byos_dark_campaign_banner.png')
          .toString(),
      overlayStrength:
          ((json['overlayStrength'] as num?)?.toDouble() ?? 0.52).clamp(0.15, 0.85),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 3,
      isVisible: json['isVisible'] != false,
    );
  }

  static const WebsiteByosCampaignConfig defaults = WebsiteByosCampaignConfig(
    eyebrow: 'CUSTOM SALAD STUDIO',
    headlinePrefix: 'YOUR SALAD.',
    headlineAccent: 'YOUR WAY.',
    description:
        'Create your own perfect bowl with fresh ingredients, your favourite toppings, and delicious combinations.',
    ctaLabel: 'BUILD YOUR SALAD',
    ctaDestination: 'byos',
    backgroundImagePath:
        'assets/images/products/byos_dark_campaign_banner.png',
  );
}

/// Future Admin CMS-ready configuration for Website Hot Picks showcase section.
class WebsiteHotPicksSectionConfig {
  final String eyebrow;
  final String heading;
  final String supportingContent;
  final List<String> selectedProductIds;
  final Color backgroundColor;
  final String? backgroundImagePath;
  final Alignment textAlignment;
  final double overlayStrength;
  final int displayOrder;
  final bool isVisible;

  const WebsiteHotPicksSectionConfig({
    required this.eyebrow,
    required this.heading,
    required this.supportingContent,
    this.selectedProductIds = const [],
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.backgroundImagePath,
    this.textAlignment = Alignment.center,
    this.overlayStrength = 0.0,
    this.displayOrder = 4,
    this.isVisible = true,
  });

  factory WebsiteHotPicksSectionConfig.fromJson(Map<String, dynamic> json) {
    final ids = (json['selectedProductIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    return WebsiteHotPicksSectionConfig(
      eyebrow: (json['eyebrow'] ?? 'POPULAR HEALTHY SALADS').toString(),
      heading: (json['heading'] ?? 'HOT PICKS').toString(),
      supportingContent: (json['supportingContent'] ??
              'Chef-crafted superfood bowls prepared fresh daily with balanced macros.')
          .toString(),
      selectedProductIds: ids,
      backgroundImagePath: json['backgroundImagePath']?.toString(),
      overlayStrength:
          ((json['overlayStrength'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 0.85),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 4,
      isVisible: json['isVisible'] != false,
    );
  }

  static const WebsiteHotPicksSectionConfig defaults =
      WebsiteHotPicksSectionConfig(
    eyebrow: 'POPULAR HEALTHY SALADS',
    heading: 'HOT PICKS',
    supportingContent:
        'Chef-crafted superfood bowls prepared fresh daily with balanced macros.',
  );
}

/// Future Admin CMS-ready Natural Product Category chip/circle definition for Website.
class WebsiteNaturalCategoryConfig {
  final String code;
  final String title;
  final String destinationTitle;
  final String imagePath;
  final int displayOrder;
  final bool isVisible;

  const WebsiteNaturalCategoryConfig({
    required this.code,
    required this.title,
    required this.destinationTitle,
    required this.imagePath,
    required this.displayOrder,
    this.isVisible = true,
  });

  factory WebsiteNaturalCategoryConfig.fromJson(Map<String, dynamic> json) {
    return WebsiteNaturalCategoryConfig(
      code: (json['code'] ?? 'VINEGAR').toString(),
      title: (json['title'] ?? '').toString(),
      destinationTitle: (json['destinationTitle'] ?? '').toString(),
      imagePath: (json['imagePath'] ?? '').toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }
}

/// Future Admin CMS-ready configuration for Website Popular Natural Products showcase section.
class WebsiteNaturalProductsSectionConfig {
  final String eyebrow;
  final String heading;
  final String supportingContent;
  final List<WebsiteNaturalCategoryConfig> categories;
  final List<String> selectedProductIds;
  final Color backgroundColor;
  final String? backgroundImagePath;
  final Alignment textAlignment;
  final double overlayStrength;
  final int displayOrder;
  final bool isVisible;

  const WebsiteNaturalProductsSectionConfig({
    required this.eyebrow,
    required this.heading,
    required this.supportingContent,
    required this.categories,
    this.selectedProductIds = const [],
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.backgroundImagePath,
    this.textAlignment = Alignment.center,
    this.overlayStrength = 0.0,
    this.displayOrder = 5,
    this.isVisible = true,
  });

  factory WebsiteNaturalProductsSectionConfig.fromJson(
      Map<String, dynamic> json) {
    final ids = (json['selectedProductIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    final rawCats = (json['categories'] as List<dynamic>?) ?? const [];
    return WebsiteNaturalProductsSectionConfig(
      eyebrow: (json['eyebrow'] ?? 'PURE & ARTISANAL PANTRY').toString(),
      heading: (json['heading'] ?? 'POPULAR NATURAL PRODUCTS').toString(),
      supportingContent: (json['supportingContent'] ??
              'Small-batch living vinegars, raw spices, artisanal sauces, and cold-pressed oils.')
          .toString(),
      categories: rawCats
          .whereType<Map<String, dynamic>>()
          .map(WebsiteNaturalCategoryConfig.fromJson)
          .toList(),
      selectedProductIds: ids,
      backgroundImagePath: json['backgroundImagePath']?.toString(),
      overlayStrength:
          ((json['overlayStrength'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 0.85),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 5,
      isVisible: json['isVisible'] != false,
    );
  }

  static const WebsiteNaturalProductsSectionConfig defaults =
      WebsiteNaturalProductsSectionConfig(
    eyebrow: 'PURE & ARTISANAL PANTRY',
    heading: 'POPULAR NATURAL PRODUCTS',
    supportingContent:
        'Small-batch living vinegars, raw spices, artisanal sauces, and cold-pressed oils.',
    categories: [
      WebsiteNaturalCategoryConfig(
        code: 'VINEGAR',
        title: 'Natural Vinegar',
        destinationTitle: 'NATURAL LIVING VINEGARS',
        imagePath: 'assets/images/categories/cat_vinegar.png',
        displayOrder: 1,
      ),
      WebsiteNaturalCategoryConfig(
        code: 'SPICES',
        title: 'Natural Spices',
        destinationTitle: 'NATURAL ARTISANAL SPICES',
        imagePath: 'assets/images/categories/cat_spices.png',
        displayOrder: 2,
      ),
      WebsiteNaturalCategoryConfig(
        code: 'SAUCE',
        title: 'Natural Sauce',
        destinationTitle: 'NATURAL ARTISANAL SAUCES',
        imagePath: 'assets/images/categories/cat_sauce.png',
        displayOrder: 3,
      ),
      WebsiteNaturalCategoryConfig(
        code: 'OIL',
        title: 'Natural Oil',
        destinationTitle: 'COLD-PRESSED NATURAL OILS',
        imagePath: 'assets/images/categories/cat_oil.png',
        displayOrder: 4,
      ),
    ],
  );
}

/// Future Admin CMS-ready independent card configuration inside the combined
/// Website Subscription + Build Your Own Salad showcase section.
class WebsiteCampaignCardConfig {
  final String id;
  final String slotKey;
  final String eyebrow;
  final String headingPrefix;
  final String headingAccent;
  final String description;
  final String ctaLabel;
  final String routeName;
  final String backgroundImagePath;
  final Alignment imageAlignment;
  final double overlayStrength;
  final int displayOrder;
  final bool isVisible;

  const WebsiteCampaignCardConfig({
    required this.id,
    required this.slotKey,
    required this.eyebrow,
    required this.headingPrefix,
    required this.headingAccent,
    required this.description,
    required this.ctaLabel,
    required this.routeName,
    required this.backgroundImagePath,
    this.imageAlignment = Alignment.center,
    this.overlayStrength = 0.78,
    required this.displayOrder,
    this.isVisible = true,
  });

  factory WebsiteCampaignCardConfig.fromJson(Map<String, dynamic> json) {
    return WebsiteCampaignCardConfig(
      id: (json['id'] ?? '').toString(),
      slotKey: (json['slotKey'] ?? '').toString(),
      eyebrow: (json['eyebrow'] ?? '').toString(),
      headingPrefix: (json['headingPrefix'] ?? '').toString(),
      headingAccent: (json['headingAccent'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      ctaLabel: (json['ctaLabel'] ?? '').toString(),
      routeName: (json['routeName'] ?? '/subscriptions').toString(),
      backgroundImagePath: (json['backgroundImagePath'] ?? '').toString(),
      overlayStrength:
          ((json['overlayStrength'] as num?)?.toDouble() ?? 0.78).clamp(0.20, 0.92),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }
}

/// Future Admin CMS-ready container config holding the two independent
/// Subscription & Build Your Own Salad Website cards.
class WebsiteCampaignCardsSectionConfig {
  final List<WebsiteCampaignCardConfig> cards;
  final Color backgroundColor;
  final double maxContentWidth;
  final int displayOrder;
  final bool isVisible;

  const WebsiteCampaignCardsSectionConfig({
    required this.cards,
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.maxContentWidth = 1240,
    this.displayOrder = 2,
    this.isVisible = true,
  });

  factory WebsiteCampaignCardsSectionConfig.fromJson(Map<String, dynamic> json) {
    final rawCards = (json['cards'] as List<dynamic>?) ?? const [];
    return WebsiteCampaignCardsSectionConfig(
      cards: rawCards
          .whereType<Map<String, dynamic>>()
          .map(WebsiteCampaignCardConfig.fromJson)
          .toList(),
      maxContentWidth:
          ((json['maxContentWidth'] as num?)?.toDouble() ?? 1240).clamp(960, 1440),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 2,
      isVisible: json['isVisible'] != false,
    );
  }

  static const WebsiteCampaignCardsSectionConfig defaults =
      WebsiteCampaignCardsSectionConfig(
    cards: [
      WebsiteCampaignCardConfig(
        id: 'web-card-subscriptions',
        slotKey: 'website.campaign.subscriptions',
        eyebrow: 'PLANNED MEAL SUBSCRIPTIONS',
        headingPrefix: 'SUBSCRIBE TO A',
        headingAccent: 'HEALTHIER LIFESTYLE',
        description:
            'Fresh meals. Flexible plans. A healthier everyday routine.',
        ctaLabel: 'SUBSCRIBE NOW',
        routeName: '/subscriptions',
        backgroundImagePath: 'assets/images/subscriptions/sub_lifestyle_prep.png',
        imageAlignment: Alignment(0.32, -0.22),
        overlayStrength: 0.82,
        displayOrder: 1,
      ),
    ],
  );
}

/// Admin CMS-ready Footer Link item model.
class WebsiteFooterLinkConfig {
  final String id;
  final String label;
  final String route;
  final int displayOrder;
  final bool isVisible;

  const WebsiteFooterLinkConfig({
    required this.id,
    required this.label,
    required this.route,
    required this.displayOrder,
    this.isVisible = true,
  });

  factory WebsiteFooterLinkConfig.fromJson(Map<String, dynamic> json) {
    return WebsiteFooterLinkConfig(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      route: (json['route'] ?? '/').toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'route': route,
        'displayOrder': displayOrder,
        'isVisible': isVisible,
      };
}

/// Admin CMS-ready Footer Navigation Column model (supports column reordering,
/// link addition/removal, visibility, and link sorting).
class WebsiteFooterNavColumnConfig {
  final String id;
  final String title;
  final List<WebsiteFooterLinkConfig> links;
  final int displayOrder;
  final bool isVisible;

  const WebsiteFooterNavColumnConfig({
    required this.id,
    required this.title,
    required this.links,
    required this.displayOrder,
    this.isVisible = true,
  });

  factory WebsiteFooterNavColumnConfig.fromJson(Map<String, dynamic> json) {
    final rawLinks = (json['links'] as List<dynamic>?) ?? const [];
    return WebsiteFooterNavColumnConfig(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      links: rawLinks
          .whereType<Map<String, dynamic>>()
          .map(WebsiteFooterLinkConfig.fromJson)
          .toList(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'links': links.map((e) => e.toJson()).toList(),
        'displayOrder': displayOrder,
        'isVisible': isVisible,
      };
}

/// Admin CMS-ready Social Media link model for the Website Global Footer.
class WebsiteFooterSocialLinkConfig {
  final String id;
  final String platform;
  final String label;
  final String iconKey;
  final String url;
  final int displayOrder;
  final bool isVisible;

  const WebsiteFooterSocialLinkConfig({
    required this.id,
    required this.platform,
    required this.label,
    String? iconKey,
    required this.url,
    required this.displayOrder,
    this.isVisible = true,
  }) : iconKey = iconKey ?? platform;

  WebsiteFooterSocialLinkConfig copyWith({
    String? id,
    String? platform,
    String? label,
    String? iconKey,
    String? url,
    int? displayOrder,
    bool? isVisible,
  }) {
    return WebsiteFooterSocialLinkConfig(
      id: id ?? this.id,
      platform: platform ?? this.platform,
      label: label ?? this.label,
      iconKey: iconKey ?? this.iconKey,
      url: url ?? this.url,
      displayOrder: displayOrder ?? this.displayOrder,
      isVisible: isVisible ?? this.isVisible,
    );
  }

  factory WebsiteFooterSocialLinkConfig.fromJson(Map<String, dynamic> json) {
    final platform = (json['platform'] ?? '').toString().trim().toLowerCase();
    final rawIcon = (json['iconKey'] ?? json['icon'] ?? '').toString().trim();
    return WebsiteFooterSocialLinkConfig(
      id: (json['id'] ?? '').toString(),
      platform: platform,
      label: (json['label'] ?? '').toString(),
      iconKey: rawIcon.isNotEmpty ? rawIcon : platform,
      url: (json['url'] ?? '').toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'platform': platform,
        'label': label,
        'iconKey': iconKey,
        'url': url,
        'displayOrder': displayOrder,
        'isVisible': isVisible,
      };
}

/// Admin CMS-ready Footer Brand Section configuration.
class WebsiteFooterBrandConfig {
  final String logoAssetPath;
  final String? logoUrl;
  final String tagline;
  final String description;
  final bool isVisible;

  const WebsiteFooterBrandConfig({
    this.logoAssetPath = 'assets/images/logo/saladova_logo.png',
    this.logoUrl,
    this.tagline = 'Eat Fresh. Live Bold.',
    this.description =
        'Fresh nutrient-dense salads, custom bowls, artisanal natural pantry, and daily meal subscriptions.',
    this.isVisible = true,
  });

  factory WebsiteFooterBrandConfig.fromJson(Map<String, dynamic> json) {
    return WebsiteFooterBrandConfig(
      logoAssetPath:
          (json['logoAssetPath'] ?? 'assets/images/logo/saladova_logo.png')
              .toString(),
      logoUrl: json['logoUrl']?.toString(),
      tagline: (json['tagline'] ?? 'Eat Fresh. Live Bold.').toString(),
      description: (json['description'] ??
              'Fresh nutrient-dense salads, custom bowls, artisanal natural pantry, and daily meal subscriptions.')
          .toString(),
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'logoAssetPath': logoAssetPath,
        'logoUrl': logoUrl,
        'tagline': tagline,
        'description': description,
        'isVisible': isVisible,
      };
}

/// Admin CMS-ready Footer Contact Information configuration.
class WebsiteFooterContactConfig {
  final String title;
  final String? supportPhone;
  final String? supportEmail;
  final String? supportWhatsapp;
  final String? address;
  final bool showPhone;
  final bool showEmail;
  final bool showWhatsapp;
  final bool showAddress;
  final String socialHeading;
  final bool showSocialLinks;
  final List<WebsiteFooterSocialLinkConfig> socialLinks;
  final bool showAppDownloadBadges;
  final String? googlePlayUrl;
  final String? appStoreUrl;
  final bool isVisible;

  /// Default Admin-configurable social media channels (profile URLs left blank
  /// until supplied in Admin CMS).
  static const List<WebsiteFooterSocialLinkConfig> defaultSocialLinks = [
    WebsiteFooterSocialLinkConfig(
      id: 'social-facebook',
      platform: 'facebook',
      label: 'Facebook',
      iconKey: 'facebook',
      url: '',
      displayOrder: 1,
      isVisible: true,
    ),
    WebsiteFooterSocialLinkConfig(
      id: 'social-instagram',
      platform: 'instagram',
      label: 'Instagram',
      iconKey: 'instagram',
      url: '',
      displayOrder: 2,
      isVisible: true,
    ),
    WebsiteFooterSocialLinkConfig(
      id: 'social-youtube',
      platform: 'youtube',
      label: 'YouTube',
      iconKey: 'youtube',
      url: '',
      displayOrder: 3,
      isVisible: true,
    ),
    WebsiteFooterSocialLinkConfig(
      id: 'social-linkedin',
      platform: 'linkedin',
      label: 'LinkedIn',
      iconKey: 'linkedin',
      url: '',
      displayOrder: 4,
      isVisible: true,
    ),
  ];

  const WebsiteFooterContactConfig({
    this.title = 'Contact Us',
    this.supportPhone,
    this.supportEmail,
    this.supportWhatsapp,
    this.address,
    this.showPhone = true,
    this.showEmail = true,
    this.showWhatsapp = true,
    this.showAddress = true,
    this.socialHeading = 'Follow Us',
    this.showSocialLinks = true,
    this.socialLinks = defaultSocialLinks,
    this.showAppDownloadBadges = true,
    this.googlePlayUrl,
    this.appStoreUrl,
    this.isVisible = true,
  });

  factory WebsiteFooterContactConfig.fromJson(Map<String, dynamic> json) {
    final rawSocial = (json['socialLinks'] as List<dynamic>?) ?? const [];
    final parsedSocial = rawSocial
        .whereType<Map<String, dynamic>>()
        .map(WebsiteFooterSocialLinkConfig.fromJson)
        .toList();
    return WebsiteFooterContactConfig(
      title: (json['title'] ?? 'Contact Us').toString(),
      supportPhone: json['supportPhone']?.toString(),
      supportEmail: json['supportEmail']?.toString(),
      supportWhatsapp: json['supportWhatsapp']?.toString(),
      address: json['address']?.toString(),
      showPhone: json['showPhone'] != false,
      showEmail: json['showEmail'] != false,
      showWhatsapp: json['showWhatsapp'] != false,
      showAddress: json['showAddress'] != false,
      socialHeading: (json['socialHeading'] ?? 'Follow Us').toString(),
      showSocialLinks: json['showSocialLinks'] != false,
      socialLinks: parsedSocial.isEmpty ? defaultSocialLinks : parsedSocial,
      showAppDownloadBadges: json['showAppDownloadBadges'] != false,
      googlePlayUrl: json['googlePlayUrl']?.toString(),
      appStoreUrl: json['appStoreUrl']?.toString(),
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'supportPhone': supportPhone,
        'supportEmail': supportEmail,
        'supportWhatsapp': supportWhatsapp,
        'address': address,
        'showPhone': showPhone,
        'showEmail': showEmail,
        'showWhatsapp': showWhatsapp,
        'showAddress': showAddress,
        'socialHeading': socialHeading,
        'showSocialLinks': showSocialLinks,
        'socialLinks': socialLinks.map((e) => e.toJson()).toList(),
        'showAppDownloadBadges': showAppDownloadBadges,
        'googlePlayUrl': googlePlayUrl,
        'appStoreUrl': appStoreUrl,
        'isVisible': isVisible,
      };
}

/// Admin CMS-ready Payment Method badge metadata for the Footer bottom strip.
class WebsiteFooterPaymentMethodConfig {
  final String id;
  final String code;
  final String label;
  final int displayOrder;
  final bool isVisible;

  const WebsiteFooterPaymentMethodConfig({
    required this.id,
    required this.code,
    required this.label,
    required this.displayOrder,
    this.isVisible = true,
  });

  factory WebsiteFooterPaymentMethodConfig.fromJson(Map<String, dynamic> json) {
    return WebsiteFooterPaymentMethodConfig(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'label': label,
        'displayOrder': displayOrder,
        'isVisible': isVisible,
      };
}

/// Admin CMS-ready Bottom Strip configuration (copyright, legal links, payments).
class WebsiteFooterBottomStripConfig {
  final String copyrightOwner;
  final String? customCopyrightText;
  final bool showTermsLink;
  final String termsLabel;
  final String termsRoute;
  final bool showPrivacyLink;
  final String privacyLabel;
  final String privacyRoute;
  final bool showPaymentMethods;
  final List<WebsiteFooterPaymentMethodConfig> paymentMethods;

  const WebsiteFooterBottomStripConfig({
    this.copyrightOwner = 'SALADOVA',
    this.customCopyrightText,
    this.showTermsLink = true,
    this.termsLabel = 'Terms & Conditions',
    this.termsRoute = '/terms-of-use',
    this.showPrivacyLink = true,
    this.privacyLabel = 'Privacy Policy',
    this.privacyRoute = '/privacy-policy',
    this.showPaymentMethods = true,
    this.paymentMethods = const [
      WebsiteFooterPaymentMethodConfig(
        id: 'pay-upi',
        code: 'UPI',
        label: 'UPI',
        displayOrder: 1,
      ),
      WebsiteFooterPaymentMethodConfig(
        id: 'pay-card',
        code: 'CARD',
        label: 'Cards',
        displayOrder: 2,
      ),
      WebsiteFooterPaymentMethodConfig(
        id: 'pay-cod',
        code: 'COD',
        label: 'Cash on Delivery',
        displayOrder: 3,
      ),
    ],
  });

  String resolveCopyrightText(int currentYear) {
    final custom = customCopyrightText?.trim();
    if (custom != null && custom.isNotEmpty) {
      return custom.replaceAll('{year}', '$currentYear');
    }
    return '© $currentYear $copyrightOwner. All rights reserved.';
  }

  factory WebsiteFooterBottomStripConfig.fromJson(Map<String, dynamic> json) {
    final rawPayments = (json['paymentMethods'] as List<dynamic>?) ?? const [];
    return WebsiteFooterBottomStripConfig(
      copyrightOwner: (json['copyrightOwner'] ?? 'SALADOVA').toString(),
      customCopyrightText: json['customCopyrightText']?.toString(),
      showTermsLink: json['showTermsLink'] != false,
      termsLabel: (json['termsLabel'] ?? 'Terms & Conditions').toString(),
      termsRoute: (json['termsRoute'] ?? '/terms').toString(),
      showPrivacyLink: json['showPrivacyLink'] != false,
      privacyLabel: (json['privacyLabel'] ?? 'Privacy Policy').toString(),
      privacyRoute: (json['privacyRoute'] ?? '/privacy').toString(),
      showPaymentMethods: json['showPaymentMethods'] != false,
      paymentMethods: rawPayments.isEmpty
          ? WebsiteFooterConfig.defaults.bottomStrip.paymentMethods
          : rawPayments
              .whereType<Map<String, dynamic>>()
              .map(WebsiteFooterPaymentMethodConfig.fromJson)
              .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'copyrightOwner': copyrightOwner,
        'customCopyrightText': customCopyrightText,
        'showTermsLink': showTermsLink,
        'termsLabel': termsLabel,
        'termsRoute': termsRoute,
        'showPrivacyLink': showPrivacyLink,
        'privacyLabel': privacyLabel,
        'privacyRoute': privacyRoute,
        'showPaymentMethods': showPaymentMethods,
        'paymentMethods': paymentMethods.map((e) => e.toJson()).toList(),
      };
}

/// Admin CMS-ready Footer Visual Theme configuration locked to SALADOVA tokens.
class WebsiteFooterThemeConfig {
  final Color backgroundColor;
  final Color headingColor;
  final Color textColor;
  final Color linkHoverColor;
  final Color accentColor;
  final Color borderColor;

  const WebsiteFooterThemeConfig({
    this.backgroundColor = const Color(0xFFFAF8FC),
    this.headingColor = const Color(0xFF272139),
    this.textColor = const Color(0xFF756F86),
    this.linkHoverColor = const Color(0xFF500073),
    this.accentColor = const Color(0xFFAFDB0D),
    this.borderColor = const Color(0xFFEBE7F2),
  });
}

/// Central Admin CMS-ready Global Footer configuration separating content,
/// visibility, ordering, contact channels, and theme from presentation.
class WebsiteFooterConfig {
  final bool isVisible;
  final double maxContentWidth;
  final List<String> sectionOrder;
  final WebsiteFooterBrandConfig brand;
  final List<WebsiteFooterNavColumnConfig> navigationColumns;
  final WebsiteFooterContactConfig contact;
  final WebsiteFooterBottomStripConfig bottomStrip;
  final WebsiteFooterThemeConfig theme;
  final bool showOnCompactMobile;

  const WebsiteFooterConfig({
    this.isVisible = true,
    this.maxContentWidth = 1240,
    this.sectionOrder = const [
      'brand',
      'explore',
      'support',
      'contact',
    ],
    required this.brand,
    required this.navigationColumns,
    required this.contact,
    required this.bottomStrip,
    this.theme = const WebsiteFooterThemeConfig(),
    this.showOnCompactMobile = true,
  });

  factory WebsiteFooterConfig.fromJson(Map<String, dynamic> json) {
    final rawCols = (json['navigationColumns'] as List<dynamic>?) ?? const [];
    final rawOrder = (json['sectionOrder'] as List<dynamic>?) ?? const [];
    return WebsiteFooterConfig(
      isVisible: json['isVisible'] != false,
      maxContentWidth:
          ((json['maxContentWidth'] as num?)?.toDouble() ?? 1240).clamp(960, 1440),
      sectionOrder: rawOrder.isEmpty
          ? defaults.sectionOrder
          : rawOrder.map((e) => e.toString()).toList(),
      brand: json['brand'] is Map<String, dynamic>
          ? WebsiteFooterBrandConfig.fromJson(
              json['brand'] as Map<String, dynamic>)
          : defaults.brand,
      navigationColumns: rawCols.isEmpty
          ? defaults.navigationColumns
          : rawCols
              .whereType<Map<String, dynamic>>()
              .map(WebsiteFooterNavColumnConfig.fromJson)
              .toList(),
      contact: json['contact'] is Map<String, dynamic>
          ? WebsiteFooterContactConfig.fromJson(
              json['contact'] as Map<String, dynamic>)
          : defaults.contact,
      bottomStrip: json['bottomStrip'] is Map<String, dynamic>
          ? WebsiteFooterBottomStripConfig.fromJson(
              json['bottomStrip'] as Map<String, dynamic>)
          : defaults.bottomStrip,
      showOnCompactMobile: json['showOnCompactMobile'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'isVisible': isVisible,
        'maxContentWidth': maxContentWidth,
        'sectionOrder': sectionOrder,
        'brand': brand.toJson(),
        'navigationColumns':
            navigationColumns.map((e) => e.toJson()).toList(),
        'contact': contact.toJson(),
        'bottomStrip': bottomStrip.toJson(),
        'showOnCompactMobile': showOnCompactMobile,
      };

  static const WebsiteFooterConfig defaults = WebsiteFooterConfig(
    brand: WebsiteFooterBrandConfig(),
    navigationColumns: [
      WebsiteFooterNavColumnConfig(
        id: 'explore',
        title: 'Explore',
        displayOrder: 1,
        links: [
          WebsiteFooterLinkConfig(
            id: 'nav-home',
            label: 'Home',
            route: '/',
            displayOrder: 1,
          ),
          WebsiteFooterLinkConfig(
            id: 'nav-salads',
            label: 'Salads',
            route: '/salads',
            displayOrder: 2,
          ),
          WebsiteFooterLinkConfig(
            id: 'nav-beverages',
            label: 'Beverages',
            route: '/beverages',
            displayOrder: 3,
          ),
          WebsiteFooterLinkConfig(
            id: 'nav-sandwiches',
            label: 'Sandwiches',
            route: '/sandwiches',
            displayOrder: 4,
          ),
          WebsiteFooterLinkConfig(
            id: 'nav-natural',
            label: 'Natural Products',
            route: '/natural-products',
            displayOrder: 5,
          ),
          WebsiteFooterLinkConfig(
            id: 'nav-subscriptions',
            label: 'Subscriptions',
            route: '/subscriptions',
            displayOrder: 6,
          ),
          WebsiteFooterLinkConfig(
            id: 'nav-byos',
            label: 'Build Your Own Salad',
            route: '/build-your-own-salad',
            displayOrder: 7,
          ),
        ],
      ),
      WebsiteFooterNavColumnConfig(
        id: 'support',
        title: 'Customer Support',
        displayOrder: 2,
        links: [
          WebsiteFooterLinkConfig(
            id: 'sup-contact',
            label: 'Contact Us',
            route: '/contact',
            displayOrder: 1,
          ),
          WebsiteFooterLinkConfig(
            id: 'sup-account',
            label: 'My Account',
            route: '/account',
            displayOrder: 2,
          ),
          WebsiteFooterLinkConfig(
            id: 'sup-orders',
            label: 'Order History',
            route: '/account/orders',
            displayOrder: 3,
          ),
          WebsiteFooterLinkConfig(
            id: 'sup-terms',
            label: 'Terms & Conditions',
            route: '/terms-of-use',
            displayOrder: 4,
          ),
          WebsiteFooterLinkConfig(
            id: 'sup-privacy',
            label: 'Privacy Policy',
            route: '/privacy-policy',
            displayOrder: 5,
          ),
        ],
      ),
    ],
    contact: WebsiteFooterContactConfig(),
    bottomStrip: WebsiteFooterBottomStripConfig(),
  );
}
