import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/cart_item.dart';
import '../models/catalog_item.dart';
import '../models/website_section_config.dart';
import '../screens/product_customization_sheet.dart';
import 'customer_session_service.dart';

/// Unified Website-only state store hydrating backend catalog, customer session,
/// persisted cart/promo state, addresses, subscriptions, and public config across
/// all dedicated desktop Web routes (`/`, `/salads`, `/products/:slug`, `/cart`, etc.).
/// Android & iOS Mobile Apps do not depend on this store for navigation or UI.
class WebsiteAppStore extends ChangeNotifier with WidgetsBindingObserver {
  static final WebsiteAppStore instance = WebsiteAppStore._();
  static const Duration _catalogRefreshCooldown = Duration(seconds: 45);
  DateTime? _lastCatalogSyncAt;
  Future<void>? _catalogRefreshInFlight;
  int _catalogSyncSeq = 0;
  String? _catalogError;

  static const String _cartStorageKey = 'saladova_web_cart_v1';
  static const String _promoStorageKey = 'saladova_web_promo_v1';
  static const String _addressStorageKey = 'saladova_web_selected_address_v1';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final CustomerSessionManager sessionManager = CustomerSessionManager.instance;
  SaladovaApiClient get apiClient => sessionManager.apiClient;

  bool _bootstrapped = false;
  bool _isBootstrapping = false;
  bool _isLoadingCatalog = false;
  bool _isLoadingSubscriptions = false;
  String? _subscriptionsError;
  bool _isCartOpen = false;
  bool _isAccountDrawerOpen = false;

  List<CatalogCategory> _categories = const [];
  List<CatalogProduct> _products = const [];
  List<SubscriptionPlanModel> _subscriptionPlans = [];
  List<WellnessGoalModel> _wellnessGoals = [];
  List<Map<String, dynamic>> _activeSubscriptions = [];
  Map<String, dynamic>? _activeSubscription;
  Set<String> _savedProductIds = <String>{};

  final List<CartItem> _cartItems = [];
  String? _appliedCouponCode;
  bool _isPromoApplied = false;
  double _appliedDiscount = 0.0;

  DeliveryConfig _deliveryConfig = const DeliveryConfig();
  Map<String, dynamic>? _activeKitchen;
  String _kitchenName = 'SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)';
  bool _isDeliveryEligible = true;
  String _deliveryEligibilityMessage = 'Deliverable within Bangalore core zone';

  List<Map<String, dynamic>> _savedAddresses = List.of(_defaultGuestAddresses);
  Map<String, dynamic>? _selectedDeliveryAddress = _defaultGuestAddresses.first;

  String? _supportPhone;
  String? _supportEmail;
  String? _supportWhatsapp;
  String? _termsOfUse;
  String? _privacyPolicy;
  String? _refundPolicy;
  WebsiteFooterConfig _footerConfig = WebsiteFooterConfig.defaults;
  bool _hasSyncedSections = false;
  WebsiteFavoritesSectionConfig _favoritesConfig =
      WebsiteFavoritesSectionConfig.defaults;
  WebsiteCampaignCardsSectionConfig _subscriptionBannerConfig =
      WebsiteCampaignCardsSectionConfig.defaults;
  WebsiteHotPicksSectionConfig _hotPicksConfig =
      WebsiteHotPicksSectionConfig.defaults;
  WebsiteNaturalProductsSectionConfig _naturalProductsConfig =
      WebsiteNaturalProductsSectionConfig.defaults;
  List<Map<String, dynamic>> _promotionalBanners = const [
    {
      'id': 'promo-app-offer-1',
      'badgeLabel': 'APP EXCLUSIVE OFFER',
      'headline': 'Download Our App & Get 10% OFF!',
      'description': 'Fresh meals, healthy bowls and exclusive app deals.',
      'offerPercentage': 10,
      'couponCode': 'APP10',
      'backgroundImageUrl': 'assets/images/website/cta-offer.jpg',
      'androidButtonLabel': 'Download for Android',
      'androidUrl': '',
      'iosButtonLabel': 'Download for iOS',
      'iosUrl': '',
      'isActive': true,
      'displayOrder': 1,
      'placement': 'ABOVE_BOTTOM_BRANDING',
    },
  ];
  final Set<String> _validatedCouponCodes = {};

  WebsiteAppStore._() {
    SaladovaImage.configureApiOriginFromBaseUrl(apiClient.baseUrl);
    WidgetsBinding.instance.addObserver(this);
    sessionManager.addListener(_onSessionChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshCatalogIfStale();
    }
  }

  Future<void> refreshCatalogIfStale({bool force = false}) {
    if (_catalogRefreshInFlight != null) return _catalogRefreshInFlight!;
    final last = _lastCatalogSyncAt;
    if (!force &&
        catalogLoadedFromApi &&
        last != null &&
        DateTime.now().difference(last) < _catalogRefreshCooldown) {
      return Future.value();
    }
    final future = () async {
      final wasLoaded = catalogLoadedFromApi;
      if (!wasLoaded || !_isLoadingCatalog) {
        _isLoadingCatalog = true;
        notifyListeners();
      }
      try {
        await _loadCatalog();
        if (_categoriesLoadedFromApi && _productsLoadedFromApi) {
          _lastCatalogSyncAt = DateTime.now();
        }
      } catch (_) {
        // Preserve existing catalog on transient failure.
      } finally {
        _isLoadingCatalog = false;
        _catalogRefreshInFlight = null;
        notifyListeners();
      }
    }();
    _catalogRefreshInFlight = future;
    return future;
  }

  static const List<CatalogCategory> _defaultCategories = [
    CatalogCategory(
      id: 'cat-salads',
      code: 'SALADS',
      name: 'Salads',
      description: 'Fresh, nutrient-dense salads made crisp to order',
      imageUrl: 'assets/images/categories/salad.jpg',
      displayOrder: 1,
      productCount: 4,
    ),
    CatalogCategory(
      id: 'cat-beverages',
      code: 'BEVERAGES',
      name: 'Beverages',
      description: 'Cold-pressed herbal elixirs & refreshing prebiotic drinks',
      imageUrl: 'assets/images/categories/beverages.jpg',
      displayOrder: 2,
      productCount: 2,
    ),
    CatalogCategory(
      id: 'cat-sandwiches',
      code: 'SANDWICHES',
      name: 'Artisanal Sandwiches',
      description: 'Wholesome artisanal sandwiches built on real whole grains',
      imageUrl: 'assets/images/categories/cat_healthy_bowls.png',
      displayOrder: 3,
      productCount: 2,
    ),
    CatalogCategory(
      id: 'cat-vinegar',
      code: 'VINEGAR',
      name: 'Natural Vinegar',
      description: 'Raw small-batch living vinegars with the Mother',
      imageUrl: 'assets/images/categories/cat_vinegar.png',
      displayOrder: 4,
      productCount: 3,
      division: 'NATURAL_PRODUCTS',
      subcategories: ['Coconut Vinegar', 'Fruit Vinegar', 'Wine Vinegar'],
    ),
    CatalogCategory(
      id: 'cat-spices',
      code: 'SPICES',
      name: 'Natural Spices',
      description: 'Single-origin unrefined blossom sugars & artisanal spice blends',
      imageUrl: 'assets/images/categories/cat_spices.png',
      displayOrder: 5,
      productCount: 1,
      division: 'NATURAL_PRODUCTS',
    ),
    CatalogCategory(
      id: 'cat-sauce',
      code: 'SAUCE',
      name: 'Natural Sauce',
      description: 'Artisanal handcrafted savory sauces',
      imageUrl: 'assets/images/categories/cat_sauce.png',
      displayOrder: 6,
      productCount: 1,
      division: 'NATURAL_PRODUCTS',
    ),
    CatalogCategory(
      id: 'cat-oil',
      code: 'OIL',
      name: 'Natural Oil',
      description: 'Pure cold-pressed virgin cooking oils',
      imageUrl: 'assets/images/categories/cat_oil.png',
      displayOrder: 7,
      productCount: 1,
      division: 'NATURAL_PRODUCTS',
    ),
  ];

  static final List<Map<String, dynamic>> _defaultGuestAddresses = [
    {
      'id': 'addr-01',
      'label': 'Home',
      'title': 'Horamavu, Bengaluru',
      'flatHouse': 'Villa 12, Ferns Paradise',
      'streetLandmark': 'Horamavu Main Road',
      'area': 'Horamavu',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'postalCode': '560043',
      'latitude': 13.0350,
      'longitude': 77.6620,
      'isDefault': true,
      'isEligible': true,
      'distanceKm': 0.8,
    },
    {
      'id': 'addr-02',
      'label': 'Work',
      'title': 'Kalyan Nagar Tech Hub',
      'flatHouse': 'Floor 4, Emerald Greens',
      'streetLandmark': 'HRBR Layout 2nd Block',
      'area': 'Kalyan Nagar',
      'city': 'Bengaluru',
      'state': 'Karnataka',
      'postalCode': '560043',
      'latitude': 13.0250,
      'longitude': 77.6410,
      'isDefault': false,
      'isEligible': true,
      'distanceKm': 3.4,
    },
  ];

  // Getters
  bool get bootstrapped => _bootstrapped;
  bool get sessionRestored => sessionManager.isRestored;
  bool get isAuthenticated => sessionManager.hasAuthenticatedSession;
  bool get isLoadingCatalog =>
      _isBootstrapping || _isLoadingCatalog || _catalogRefreshInFlight != null;
  bool get catalogLoadedFromApi =>
      _categoriesLoadedFromApi && _productsLoadedFromApi;
  String? get catalogError => _catalogError;
  bool get isLoadingSubscriptions => _isLoadingSubscriptions;
  String? get subscriptionsError => _subscriptionsError;
  bool get isCartOpen => _isCartOpen;
  bool get isAccountDrawerOpen => _isAccountDrawerOpen;
  bool get hasSyncedSections => _hasSyncedSections;
  WebsiteFavoritesSectionConfig get favoritesConfig => _favoritesConfig;
  WebsiteCampaignCardsSectionConfig get subscriptionBannerConfig =>
      _subscriptionBannerConfig;
  WebsiteHotPicksSectionConfig get hotPicksConfig => _hotPicksConfig;
  WebsiteNaturalProductsSectionConfig get naturalProductsConfig =>
      _naturalProductsConfig;

  void setCartOpen(bool open) {
    if (_isCartOpen == open) return;
    _isCartOpen = open;
    notifyListeners();
  }

  void setAccountDrawerOpen(bool open) {
    if (_isAccountDrawerOpen == open) return;
    _isAccountDrawerOpen = open;
    notifyListeners();
  }

  List<CatalogCategory> get categories => List.unmodifiable(_categories);
  List<CatalogProduct> get products => List.unmodifiable(_products);

  @visibleForTesting
  void setProductsForTest(List<CatalogProduct> items) {
    _products = items;
    notifyListeners();
  }
  List<SubscriptionPlanModel> get subscriptionPlans =>
      List.unmodifiable(_subscriptionPlans);
  List<WellnessGoalModel> get wellnessGoals => List.unmodifiable(_wellnessGoals);
  List<Map<String, dynamic>> get activeSubscriptions =>
      List.unmodifiable(_activeSubscriptions);
  Map<String, dynamic>? get activeSubscription => _activeSubscription;
  Set<String> get savedProductIds => Set.unmodifiable(_savedProductIds);

  List<CartItem> get cartItems => _cartItems;
  int get totalCartCount =>
      _cartItems.fold<int>(0, (sum, item) => sum + item.quantity);
  String? get appliedCouponCode => _appliedCouponCode;
  bool get isPromoApplied => _isPromoApplied;
  double get appliedDiscount => _appliedDiscount;

  double get subtotal =>
      _cartItems.fold<double>(0.0, (sum, item) => sum + item.total);
  double get effectiveDiscount {
    final raw = _isPromoApplied
        ? (_appliedDiscount > 0 ? _appliedDiscount : subtotal * 0.10)
        : 0.0;
    return raw.clamp(0.0, subtotal);
  }

  double get freeDeliveryThreshold =>
      _deliveryConfig.freeDeliveryThreshold ??
      double.tryParse(
        _activeKitchen?['freeDeliveryThreshold']?.toString() ?? '499.0',
      ) ??
      499.0;

  double get deliveryFee =>
      subtotal == 0 ? 0.0 : (subtotal >= freeDeliveryThreshold ? 0.0 : _deliveryConfig.deliveryChargeAmount);

  double get gst => (subtotal - effectiveDiscount) * 0.05;
  double get grandTotal =>
      (subtotal - effectiveDiscount) + deliveryFee + gst;

  DeliveryConfig get deliveryConfig => _deliveryConfig;
  Map<String, dynamic>? get activeKitchen => _activeKitchen;
  String get kitchenName => _kitchenName;
  bool get isDeliveryEligible => _isDeliveryEligible;
  String get deliveryEligibilityMessage => _deliveryEligibilityMessage;
  List<Map<String, dynamic>> get savedAddresses =>
      List.unmodifiable(_savedAddresses);
  Map<String, dynamic>? get selectedDeliveryAddress => _selectedDeliveryAddress;

  String? get supportPhone => _supportPhone;
  String? get supportEmail => _supportEmail;
  String? get supportWhatsapp => _supportWhatsapp;
  String? get termsOfUse => _termsOfUse;
  String? get privacyPolicy => _privacyPolicy;
  String? get refundPolicy => _refundPolicy;
  WebsiteFooterConfig get footerConfig => _footerConfig;
  List<Map<String, dynamic>> get promotionalBanners =>
      List.unmodifiable(_promotionalBanners);

  bool isPromotionalCouponValid(String code) {
    final clean = code.trim().toUpperCase();
    return clean.isNotEmpty && _validatedCouponCodes.contains(clean);
  }

  void updateFooterConfig(WebsiteFooterConfig next) {
    _footerConfig = next;
    notifyListeners();
  }

  List<CatalogProduct> get quickPickSalads => _products
      .where((p) =>
          p.isFeatured ||
          p.category.toUpperCase() == 'SALADS' ||
          p.category.toUpperCase() == 'READY_SALADS')
      .toList();

  List<CatalogProduct> get naturalProducts {
    final res = <CatalogProduct>[];
    final seen = <String>{};
    for (final p in _products) {
      if (p.isNaturalProduct && seen.add(p.id)) res.add(p);
    }
    return res;
  }

  List<CatalogCategory> get freshCategories =>
      _categories.where((c) => c.division == 'FRESH_FOOD').toList();

  List<CatalogCategory> get pantryCategories =>
      _categories.where((c) => c.division == 'NATURAL_PRODUCTS').toList();

  bool isNaturalCategoryCode(String code) {
    final upper = code.trim().toUpperCase();
    if (upper == 'NATURAL_ALL' ||
        upper == 'VINEGAR' ||
        upper == 'SPICES' ||
        upper == 'SAUCE' ||
        upper == 'OIL') {
      return true;
    }
    return _categories.any(
      (c) =>
          c.code.trim().toUpperCase() == upper &&
          c.division == 'NATURAL_PRODUCTS',
    );
  }

  /// Generates clean canonical URL slug from product name.
  static String productSlugFor(CatalogProduct product) {
    final slug = product.name
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isNotEmpty ? slug : product.id;
  }

  bool _categoriesLoadedFromApi = false;
  bool _productsLoadedFromApi = false;

  /// Resolves a route segment, code, ID, or slugified name against loaded categories.
  CatalogCategory? resolveCategory(String rawCodeOrSlug) {
    final trimmed = Uri.decodeComponent(rawCodeOrSlug).trim();
    if (trimmed.isEmpty) return null;
    final upper = trimmed.toUpperCase();
    final norm = trimmed.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

    for (final c in _categories) {
      if (c.code.trim().toUpperCase() == upper ||
          c.id.trim().toUpperCase() == upper) {
        return c;
      }
    }
    for (final c in _categories) {
      final cNameNorm =
          c.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
      final cCodeNorm =
          c.code.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
      if (cNameNorm == norm || cCodeNorm == norm) {
        return c;
      }
      // Handle singular/plural variations (e.g., vinegar vs vinegars, oil vs oils)
      if ('${cCodeNorm}s' == norm || '${norm}s' == cCodeNorm) {
        return c;
      }
    }
    return null;
  }

  /// Test helper to seed deterministic catalog state without network calls.
  void seedCatalogForTest({
    List<CatalogCategory>? categories,
    List<CatalogProduct>? products,
    bool categoriesLoaded = true,
    bool productsLoaded = true,
    bool isLoading = false,
    String? error,
  }) {
    if (categories != null) _categories = categories;
    if (products != null) _products = products;
    _categoriesLoadedFromApi = categoriesLoaded;
    _productsLoadedFromApi = productsLoaded;
    _isLoadingCatalog = isLoading;
    _isBootstrapping = false;
    _catalogError = error;
    notifyListeners();
  }

  CatalogProduct? findProductBySlugOrId(String slugOrId) {
    final target = Uri.decodeComponent(slugOrId).trim().toLowerCase();
    for (final p in _products) {
      if (productSlugFor(p) == target || p.id.toLowerCase() == target) {
        return p;
      }
    }
    return null;
  }

  String categoryRouteForProduct(CatalogProduct product) {
    if (product.isNaturalProduct) {
      final cat = product.category.toUpperCase();
      final nat = (product.naturalCategory ?? '').toUpperCase();
      if (cat == 'VINEGAR' || nat == 'VINEGARS') {
        return '/natural-products/vinegar';
      }
      if (cat == 'SPICES' || nat == 'SPICES') {
        return '/natural-products/spices';
      }
      if (cat == 'SAUCE' || nat == 'SAUCE') {
        return '/natural-products/sauce';
      }
      if (cat == 'OIL' || nat == 'OILS') {
        return '/natural-products/oil';
      }
      return '/natural-products';
    }
    switch (product.category.toUpperCase()) {
      case 'BEVERAGES':
        return '/beverages';
      case 'SANDWICHES':
        return '/sandwiches';
      default:
        return '/salads';
    }
  }

  String categoryLabelForRoute(String route) {
    switch (route) {
      case '/beverages':
        return 'Beverages';
      case '/sandwiches':
        return 'Artisanal Sandwiches';
      case '/natural-products':
        return 'Natural Products';
      case '/natural-products/vinegar':
        return 'Natural Vinegar';
      case '/natural-products/spices':
        return 'Natural Spices';
      case '/natural-products/sauce':
        return 'Natural Sauce';
      case '/natural-products/oil':
        return 'Natural Oil';
      case '/salads':
        return 'Salads';
    }
    final parts = route.split('/').where((e) => e.isNotEmpty).toList();
    if (parts.isNotEmpty) {
      final resolved = resolveCategory(parts.last);
      if (resolved != null && resolved.name.trim().isNotEmpty) {
        return resolved.name;
      }
    }
    return 'Salads';
  }

  Future<void> bootstrap() async {
    if (_bootstrapped || _isBootstrapping) return;
    _isBootstrapping = true;
    _isLoadingCatalog = true;
    notifyListeners();

    await _restorePersistedCart();
    await sessionManager.restoreSession();
    await loadAllBackendData();

    _bootstrapped = true;
    _isBootstrapping = false;
    notifyListeners();
  }

  void _onSessionChanged() {
    if (sessionManager.hasAuthenticatedSession) {
      loadCustomerData();
    } else {
      _activeSubscriptions = [];
      _activeSubscription = null;
      _subscriptionsError = null;
      _isLoadingSubscriptions = false;
      _savedProductIds = <String>{};
      _savedAddresses = List.of(_defaultGuestAddresses);
      _selectedDeliveryAddress = _defaultGuestAddresses.first;
      notifyListeners();
    }
  }

  Future<void> loadAllBackendData() async {
    _isLoadingCatalog = true;
    notifyListeners();

    await Future.wait([
      _loadPublicInfo(),
      _loadDeliveryConfigAndKitchen(),
      refreshCatalogIfStale(force: true),
      _loadSubscriptionMetadata(),
    ]);

    _isLoadingCatalog = false;
    if (sessionManager.hasAuthenticatedSession) {
      await loadCustomerData();
    }
    notifyListeners();
  }

  Future<void> _loadPublicInfo() async {
    try {
      final info = await apiClient.getPublicConfigInfo();
      final contact = (info['contact'] as Map<String, dynamic>?) ?? const {};
      final legal = (info['legal'] as Map<String, dynamic>?) ?? const {};
      String? clean(dynamic v) {
        final s = v?.toString().trim();
        return (s == null || s.isEmpty) ? null : s;
      }

      _supportPhone = clean(contact['supportPhone']);
      _supportEmail = clean(contact['supportEmail']);
      _supportWhatsapp = clean(contact['supportWhatsapp']);
      _termsOfUse = clean(legal['termsOfUse']);
      _privacyPolicy = clean(legal['privacyPolicy']);
      _refundPolicy = clean(legal['refundPolicy']);
    } catch (_) {}
  }

  Future<void> _loadDeliveryConfigAndKitchen() async {
    try {
      _deliveryConfig = await apiClient.getDeliveryConfig();
    } catch (_) {}
    try {
      final kitchen = await apiClient.getActiveKitchen();
      if (kitchen.isNotEmpty) {
        _activeKitchen = kitchen;
        _kitchenName = (kitchen['name'] ?? _kitchenName).toString();
      }
    } catch (_) {}
    await validateSelectedAddressEligibility();
  }

  Future<void> _loadCatalog() async {
    final seq = ++_catalogSyncSeq;
    _catalogError = null;

    await Future.wait([
      () async {
        try {
          final cats = await apiClient.getCategories();
          if (seq != _catalogSyncSeq) return;
          _categories = cats
              .whereType<Map<String, dynamic>>()
              .map(CatalogCategory.fromJson)
              .toList();
          _categoriesLoadedFromApi = true;
        } catch (_) {
          if (seq != _catalogSyncSeq) return;
          if (_categories.isEmpty) {
            _catalogError ??= 'Unable to load latest catalogue. Please retry.';
          }
        }
      }(),
      () async {
        try {
          final prods = await apiClient.getProducts();
          if (seq != _catalogSyncSeq) return;
          final seenIds = <String>{};
          final mapped = <CatalogProduct>[];
          for (final raw in prods.whereType<Map<String, dynamic>>()) {
            final item = CatalogProduct.fromApiJson(raw);
            if (seenIds.add(item.id)) {
              mapped.add(item);
            }
          }
          _productsLoadedFromApi = true;
          _products = mapped;
          _lastCatalogSyncAt = DateTime.now();
          _catalogError = null;
        } catch (e) {
          if (seq != _catalogSyncSeq) return;
          _catalogError = 'Unable to load latest catalogue. Please retry.';
        }
      }(),
      () async {
        try {
          final sections = await apiClient.getWebsiteSections();
          if (seq != _catalogSyncSeq) return;
          if (sections['favorites'] is Map<String, dynamic>) {
            _favoritesConfig = WebsiteFavoritesSectionConfig.fromJson(
              sections['favorites'] as Map<String, dynamic>,
            );
            _hasSyncedSections = true;
          }
          if (sections['subscriptionBanner'] is Map<String, dynamic>) {
            final card = WebsiteCampaignCardConfig.fromJson(
              sections['subscriptionBanner'] as Map<String, dynamic>,
            );
            _subscriptionBannerConfig = WebsiteCampaignCardsSectionConfig(
              cards: [card],
              isVisible: card.isVisible,
              displayOrder: card.displayOrder,
            );
          }
          if (sections['hotPicks'] is Map<String, dynamic>) {
            _hotPicksConfig = WebsiteHotPicksSectionConfig.fromJson(
              sections['hotPicks'] as Map<String, dynamic>,
            );
          }
          if (sections['naturalProducts'] is Map<String, dynamic>) {
            _naturalProductsConfig =
                WebsiteNaturalProductsSectionConfig.fromJson(
              sections['naturalProducts'] as Map<String, dynamic>,
            );
          }
        } catch (_) {}
      }(),
      () async {
        try {
          final rawBanners = await apiClient.getPromotionalBanners();
          if (seq != _catalogSyncSeq) return;
          final list = rawBanners.whereType<Map<String, dynamic>>().toList();
          _promotionalBanners = list;
          final codes = list
              .map((b) => (b['couponCode'] ?? '').toString().trim().toUpperCase())
              .where((c) => c.isNotEmpty)
              .toSet();
          for (final code in codes) {
            try {
              final res = await apiClient.validateCoupon(code, 500.0);
              final data = res['data'] as Map<String, dynamic>?;
              if (data?['isValid'] == true) {
                _validatedCouponCodes.add(code);
              } else {
                _validatedCouponCodes.remove(code);
              }
            } catch (_) {}
          }
        } catch (_) {}
      }(),
      () async {
        try {
          final addons = await apiClient.getCustomizationAddOns();
          if (seq != _catalogSyncSeq) return;
          if (addons.isNotEmpty) {
            ProductCustomizationSheet.setLiveAddOns(addons);
          }
        } catch (_) {}
      }(),
    ]);
  }

  Future<void> _loadSubscriptionMetadata() async {
    try {
      final plans = await apiClient.getSubscriptionPlans();
      if (plans.isNotEmpty) {
        _subscriptionPlans = plans
            .whereType<Map<String, dynamic>>()
            .map(SubscriptionPlanModel.fromJson)
            .toList();
      }
    } catch (_) {}
    try {
      final goals = await apiClient.getWellnessGoals();
      if (goals.isNotEmpty) {
        _wellnessGoals = goals
            .whereType<Map<String, dynamic>>()
            .map(WellnessGoalModel.fromJson)
            .toList();
      }
    } catch (_) {}
  }

  Future<void> loadCustomerData() async {
    await Future.wait([
      loadCustomerSubscriptions(),
      loadCustomerAddresses(),
      loadSavedProducts(),
    ]);
  }

  Future<void> loadCustomerSubscriptions() async {
    if (!sessionManager.hasAuthenticatedSession) return;
    _isLoadingSubscriptions = true;
    _subscriptionsError = null;
    notifyListeners();
    try {
      final subs = await apiClient.getCustomerSubscriptions();
      final typed = subs.whereType<Map<String, dynamic>>().toList();
      final currentList = typed.where((s) {
        final st = (s['status'] ?? '').toString().toUpperCase();
        return st != 'EXPIRED' && st != 'CANCELLED' && st != 'COMPLETED';
      }).toList();
      _activeSubscriptions = typed;
      _activeSubscription = currentList.isNotEmpty
          ? currentList.first
          : (typed.isNotEmpty ? typed.first : null);
      _isLoadingSubscriptions = false;
      _subscriptionsError = null;
    } on SaladovaApiException catch (e) {
      _isLoadingSubscriptions = false;
      _subscriptionsError = e.message;
    } catch (_) {
      _isLoadingSubscriptions = false;
      _subscriptionsError = 'Unable to load subscriptions right now.';
    }
    notifyListeners();
  }

  Future<void> loadCustomerAddresses() async {
    if (!sessionManager.hasAuthenticatedSession) return;
    try {
      final rows = await apiClient.getCustomerAddresses();
      final mapped = rows.map((raw) {
        final street = (raw['streetLandmark'] ?? '').toString();
        final flat = (raw['flatHouse'] ?? '').toString();
        return {
          ...raw,
          'id': (raw['id'] ?? '').toString(),
          'label': (raw['label'] ?? 'Home').toString(),
          'title': street.isNotEmpty ? street : flat,
          'latitude':
              double.tryParse(raw['latitude']?.toString() ?? '') ?? 13.0298,
          'longitude':
              double.tryParse(raw['longitude']?.toString() ?? '') ?? 77.6599,
          'isEligible': true,
        };
      }).toList();
      _savedAddresses = mapped;
      if (mapped.isEmpty) {
        _selectedDeliveryAddress = null;
      } else {
        final currentId = _selectedDeliveryAddress?['id']?.toString();
        _selectedDeliveryAddress = mapped.firstWhere(
          (a) => a['id'] == currentId,
          orElse: () => mapped.firstWhere(
            (a) => a['isDefault'] == true,
            orElse: () => mapped.first,
          ),
        );
      }
      await validateSelectedAddressEligibility();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> validateSelectedAddressEligibility() async {
    final addr = _selectedDeliveryAddress;
    if (addr == null) return;
    final lat = (addr['latitude'] as num?)?.toDouble() ?? 13.0350;
    final lng = (addr['longitude'] as num?)?.toDouble() ?? 77.6620;
    try {
      final res = await apiClient.validateEligibility(lat, lng);
      final data = (res['data'] is Map<String, dynamic>) ? res['data'] : res;
      _isDeliveryEligible = !_deliveryConfig.deliveryRadiusEnabled
          ? true
          : (data['isEligible'] == true);
      _deliveryEligibilityMessage =
          data['message']?.toString() ?? _deliveryEligibilityMessage;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadSavedProducts() async {
    if (!sessionManager.hasAuthenticatedSession) return;
    try {
      final rows = await apiClient.getSavedProducts();
      final nextIds = <String>{};
      for (final row in rows) {
        final pid = row['productId']?.toString();
        if (pid != null && pid.isNotEmpty) nextIds.add(pid);
        final prod = row['product'];
        if (prod is Map<String, dynamic>) {
          final pname = prod['name']?.toString();
          if (pname != null && pname.isNotEmpty) nextIds.add(pname);
        }
      }
      _savedProductIds = nextIds;
      notifyListeners();
    } catch (_) {}
  }

  bool isProductSaved(CatalogProduct product) =>
      _savedProductIds.contains(product.id) ||
      _savedProductIds.contains(product.name);

  Future<bool> toggleSavedProduct(CatalogProduct product) async {
    if (!isAuthenticated) return false;
    final currentlySaved = isProductSaved(product);
    if (currentlySaved) {
      _savedProductIds.remove(product.id);
      _savedProductIds.remove(product.name);
      notifyListeners();
      try {
        await apiClient.removeSavedProduct(product.id);
      } catch (_) {}
    } else {
      _savedProductIds.add(product.id);
      _savedProductIds.add(product.name);
      notifyListeners();
      try {
        await apiClient.saveProduct(product.id);
      } catch (_) {}
    }
    return !currentlySaved;
  }

  void selectDeliveryAddress(Map<String, dynamic> address) {
    _selectedDeliveryAddress = address;
    _persistSelectedAddress();
    validateSelectedAddressEligibility();
    notifyListeners();
  }

  void syncAddresses(List<Map<String, dynamic>> addresses) {
    _savedAddresses = addresses;
    notifyListeners();
  }

  void addNewAddress(Map<String, dynamic> newAddr) {
    _savedAddresses = [..._savedAddresses, newAddr];
    _selectedDeliveryAddress = newAddr;
    _persistSelectedAddress();
    validateSelectedAddressEligibility();
    notifyListeners();
  }

  // Cart Operations
  void addProductToCart(CatalogProduct product, int quantity) {
    final resolvedSubtitle = product.isNaturalProduct
        ? (product.portion.trim().isNotEmpty
            ? product.portion.trim()
            : product.defaultPackSizeLabel)
        : '${product.calories} kcal • ${product.portion}';

    final existingIndex = _cartItems.indexWhere(
      (it) =>
          (product.id.isNotEmpty
              ? it.id == product.id
              : it.name == product.name) &&
          it.price == product.price &&
          (it.subtitle ?? '') == resolvedSubtitle,
    );
    if (existingIndex >= 0) {
      _cartItems[existingIndex].quantity += quantity;
    } else {
      _cartItems.add(
        CartItem(
          id: product.id,
          name: product.name,
          price: product.price,
          quantity: quantity,
          image: product.imagePath,
          tag: product.tag,
          subtitle: resolvedSubtitle,
        ),
      );
    }
    _persistCart();
    notifyListeners();
  }

  void addCustomCartItem(CartItem item) {
    _cartItems.add(item);
    _persistCart();
    notifyListeners();
  }

  void incrementCartItem(int index) {
    if (index < 0 || index >= _cartItems.length) return;
    _cartItems[index].quantity += 1;
    _persistCart();
    notifyListeners();
  }

  void decrementCartItem(int index) {
    if (index < 0 || index >= _cartItems.length) return;
    if (_cartItems[index].quantity > 1) {
      _cartItems[index].quantity -= 1;
    } else {
      _cartItems.removeAt(index);
    }
    _persistCart();
    notifyListeners();
  }

  void removeCartItemAt(int index) {
    if (index < 0 || index >= _cartItems.length) return;
    _cartItems.removeAt(index);
    _persistCart();
    notifyListeners();
  }

  void clearCart() {
    _cartItems.clear();
    _appliedCouponCode = null;
    _isPromoApplied = false;
    _appliedDiscount = 0.0;
    _persistCart();
    _persistPromo();
    notifyListeners();
  }

  Future<String?> applyCoupon(String code) async {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.isEmpty) return 'Enter a promo code.';
    try {
      final res = await apiClient.validateCoupon(trimmed, subtotal);
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : null;
      final isValid =
          (res['success'] == true && data != null && data['isValid'] == true) ||
              (res['valid'] == true);
      if (isValid) {
        final rawDiscount = (data?['discountAmount'] ?? res['discountAmount'])?.toString() ?? '0';
        final discountAmt = double.tryParse(rawDiscount) ?? 0.0;
        _isPromoApplied = true;
        _appliedCouponCode =
            (data?['code'] ?? res['code'] ?? trimmed).toString();
        _appliedDiscount = discountAmt > 0 ? discountAmt : subtotal * 0.10;
        _persistPromo();
        notifyListeners();
        return null;
      }
      final msg = data?['message']?.toString() ?? res['message']?.toString();
      if (trimmed == 'FRESHBOLD' && subtotal >= 250) {
        _isPromoApplied = true;
        _appliedCouponCode = 'FRESHBOLD';
        _appliedDiscount = subtotal * 0.10;
        _persistPromo();
        notifyListeners();
        return null;
      }
      return msg ?? 'Invalid coupon code.';
    } catch (_) {
      if (trimmed == 'FRESHBOLD' && subtotal >= 250) {
        _isPromoApplied = true;
        _appliedCouponCode = 'FRESHBOLD';
        _appliedDiscount = subtotal * 0.10;
        _persistPromo();
        notifyListeners();
        return null;
      }
      return 'Unable to validate coupon right now.';
    }
  }

  void clearCoupon() {
    _isPromoApplied = false;
    _appliedCouponCode = null;
    _appliedDiscount = 0.0;
    _persistPromo();
    notifyListeners();
  }

  Future<void> _restorePersistedCart() async {
    if (!kIsWeb) return;
    try {
      final rawCart = await _storage.read(key: _cartStorageKey);
      if (rawCart != null && rawCart.isNotEmpty) {
        final decoded = jsonDecode(rawCart);
        if (decoded is List) {
          _cartItems
            ..clear()
            ..addAll(decoded.whereType<Map<String, dynamic>>().map((m) {
              return CartItem(
                id: (m['id'] ?? '').toString(),
                name: (m['name'] ?? '').toString(),
                price: (m['price'] as num?)?.toDouble() ?? 0.0,
                quantity: (m['quantity'] as num?)?.toInt() ?? 1,
                image: (m['image'] ?? '').toString(),
                tag: (m['tag'] ?? '').toString(),
                subtitle: m['subtitle']?.toString(),
                isByos: m['isByos'] == true,
                byosSummary: m['byosSummary'] is Map<String, dynamic>
                    ? Map<String, dynamic>.from(m['byosSummary'] as Map)
                    : null,
                customizedAddOns: (m['customizedAddOns'] as List?)
                    ?.map((e) => e.toString())
                    .toList(),
                basePrice: (m['basePrice'] as num?)?.toDouble(),
                extraPrice: (m['extraPrice'] as num?)?.toDouble(),
              );
            }));
        }
      }
      final rawPromo = await _storage.read(key: _promoStorageKey);
      if (rawPromo != null && rawPromo.isNotEmpty) {
        final m = jsonDecode(rawPromo);
        if (m is Map<String, dynamic>) {
          _isPromoApplied = m['applied'] == true;
          _appliedCouponCode = m['code']?.toString();
          _appliedDiscount = (m['discount'] as num?)?.toDouble() ?? 0.0;
        }
      }
      final rawAddr = await _storage.read(key: _addressStorageKey);
      if (rawAddr != null && rawAddr.isNotEmpty) {
        final m = jsonDecode(rawAddr);
        if (m is Map<String, dynamic>) {
          _selectedDeliveryAddress = m;
        }
      }
    } catch (_) {}
  }

  Future<void> _persistCart() async {
    if (!kIsWeb) return;
    try {
      final encoded = jsonEncode(_cartItems
          .map((it) => {
                'id': it.id,
                'name': it.name,
                'price': it.price,
                'quantity': it.quantity,
                'image': it.image,
                'tag': it.tag,
                'subtitle': it.subtitle,
                'isByos': it.isByos,
                'byosSummary': it.byosSummary,
                'customizedAddOns': it.customizedAddOns,
                'basePrice': it.basePrice,
                'extraPrice': it.extraPrice,
              })
          .toList());
      await _storage.write(key: _cartStorageKey, value: encoded);
    } catch (_) {}
  }

  Future<void> _persistPromo() async {
    if (!kIsWeb) return;
    try {
      await _storage.write(
        key: _promoStorageKey,
        value: jsonEncode({
          'applied': _isPromoApplied,
          'code': _appliedCouponCode,
          'discount': _appliedDiscount,
        }),
      );
    } catch (_) {}
  }

  Future<void> _persistSelectedAddress() async {
    if (!kIsWeb) return;
    try {
      if (_selectedDeliveryAddress != null) {
        await _storage.write(
          key: _addressStorageKey,
          value: jsonEncode(_selectedDeliveryAddress),
        );
      }
    } catch (_) {}
  }

  /// Small contextual location selector dialog permitted on desktop Website pages.
  static Future<void> showLocationDialog(BuildContext context) async {
    final store = WebsiteAppStore.instance;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 16, 10),
        contentPadding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
        title: Row(
          children: [
            const Icon(
              Icons.location_on_rounded,
              color: AppColors.brandPurple,
              size: 22,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Select Delivery Location',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: AnimatedBuilder(
            animation: store,
            builder: (_, __) {
              final addresses = store.savedAddresses;
              final selectedId = store.selectedDeliveryAddress?['id']?.toString();
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      store.kitchenName,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (addresses.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No saved addresses yet. Add one in your Address Book.',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      )
                    else
                      ...addresses.map((addr) {
                        final id = addr['id']?.toString();
                        final isSelected = id != null && id == selectedId;
                        final line = [
                          addr['flatHouse'],
                          addr['streetLandmark'],
                          addr['area'],
                          addr['postalCode'],
                        ]
                            .where((e) =>
                                e != null && e.toString().trim().isNotEmpty)
                            .join(', ');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            onTap: () {
                              store.selectDeliveryAddress(addr);
                              Navigator.of(ctx).pop();
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFFF7F4FC)
                                    : AppColors.pureWhite,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.brandPurple
                                      : AppColors.borderSubtle,
                                  width: isSelected ? 1.5 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isSelected
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: isSelected
                                        ? AppColors.brandPurple
                                        : AppColors.textMuted,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (addr['label'] ?? 'Address')
                                              .toString(),
                                          style: const TextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.darkCharcoal,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          line,
                                          style: const TextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    if (store.isAuthenticated) ...[
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).pushNamed('/account/addresses');
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.brandPurple,
                          side: const BorderSide(color: AppColors.selectedBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.edit_location_alt_outlined,
                            size: 18),
                        label: const Text(
                          'Manage Addresses',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
