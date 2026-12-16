import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import 'package:url_launcher/url_launcher.dart';
import 'models/cart_item.dart';
import 'models/catalog_item.dart';
import 'models/website_banner_config.dart';
import 'models/website_section_config.dart';
import 'screens/product_detail_sheet.dart';
import 'screens/product_customization_sheet.dart';
import 'screens/byos_stepper_sheet.dart';
import 'screens/checkout_sheet.dart';
import 'screens/cart_sheet.dart';
import 'screens/subscription/subscription_workflow_view.dart';
import 'screens/subscription/my_subscriptions_landing_view.dart';
import 'screens/subscription_detail_sheet.dart';
import 'screens/salads_category_screen.dart';
import 'screens/entry/splash_screen.dart';
import 'screens/entry/phone_login_screen.dart';
import 'screens/account/account_tab_view.dart';
import 'screens/web/website_router.dart';
import 'services/customer_session_service.dart';
import 'services/phone_auth_service.dart';
import 'services/web_url_strategy_stub.dart'
    if (dart.library.html) 'services/web_url_strategy_web.dart';
import 'services/website_app_store.dart';
import 'widgets/hot_picks_product_card.dart';
import 'widgets/natural_product_card.dart';
import 'widgets/saladova_floating_cart_bar.dart';
import 'widgets/saladova_shared_header.dart';
import 'widgets/web/website_campaign_cards_section.dart';
import 'widgets/web/website_cart_drawer.dart';
import 'widgets/web/website_favorites_section.dart';
import 'widgets/web/website_floating_dock.dart';
import 'widgets/web/website_global_footer.dart';
import 'widgets/web/website_header.dart';
import 'widgets/web/website_hero_carousel.dart';
import 'widgets/web/website_homepage_brand_signature.dart';
import 'widgets/web/website_hot_picks_section.dart';
import 'widgets/web/website_natural_products_showcase.dart';
import 'widgets/web/website_page_shell.dart';
import 'widgets/web/website_promotional_banner.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    configureWebUrlStrategy();
    WebsiteAppStore.instance.bootstrap();
  }
  runApp(const SaladovaApp());
}

class _SaladovaScrollBehavior extends MaterialScrollBehavior {
  const _SaladovaScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class SaladovaApp extends StatelessWidget {
  final PhoneAuthProvider? authProvider;
  final Duration splashDuration;

  const SaladovaApp({
    super.key,
    this.authProvider,
    this.splashDuration = const Duration(milliseconds: 1800),
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return MaterialApp(
        title: 'SALADOVA — Eat Fresh. Live Bold.',
        debugShowCheckedModeBanner: false,
        navigatorKey: websiteNavigatorKey,
        navigatorObservers: [WebsiteRouteTracker()],
        scrollBehavior: const _SaladovaScrollBehavior(),
        theme: AppTheme.lightTheme,
        builder: (ctx, child) => Stack(
          children: [
            if (child != null) child,
            const WebsiteFloatingDock(),
          ],
        ),
        onGenerateRoute: (settings) => WebsiteRouter.generateRoute(
          settings,
          homeBuilder: (_) => const MainLayoutScreen(),
        ),
        onUnknownRoute: (settings) => WebsiteRouter.generateRoute(
          RouteSettings(name: settings.name),
          homeBuilder: (_) => const MainLayoutScreen(),
        ),
      );
    }

    return MaterialApp(
      title: 'SALADOVA — Eat Fresh. Live Bold.',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _SaladovaScrollBehavior(),
      theme: AppTheme.lightTheme,
      home: SplashScreen(
        authProvider: authProvider,
        transitionDelay: splashDuration,
      ),
    );
  }
}

class MainLayoutScreen extends StatefulWidget {
  const MainLayoutScreen({super.key});

  @override
  State<MainLayoutScreen> createState() => _MainLayoutScreenState();
}

class _MainLayoutScreenState extends State<MainLayoutScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _catalogRefreshCooldown = Duration(seconds: 45);
  DateTime? _lastCatalogSyncAt;
  Future<void>? _catalogRefreshInFlight;
  int _currentNavIndex = 0;
  String _orderCategory = 'SALADS';
  String _orderDietFilter = 'ALL';
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _promoController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _hotPicksScrollController = ScrollController();
  final ScrollController _naturalProductsScrollController = ScrollController();

  // Global Keys for Smooth In-Page Navigation
  final GlobalKey _saladsForYouKey = GlobalKey();
  final GlobalKey _quickPicksKey = GlobalKey();
  final GlobalKey _naturalProductsSectionKey = GlobalKey();
  final GlobalKey _popularNaturalProductsKey = GlobalKey();
  final GlobalKey _byosSectionKey = GlobalKey();
  final GlobalKey _subscriptionsSectionKey = GlobalKey();

  // Hero Carousel State
  late final PageController _heroPageController;
  int _currentHeroPage = 0;
  Timer? _heroTimer;

  bool _isPromoApplied = false;
  String? _appliedCouponCode;
  double _appliedDiscount = 0.0;

  final CustomerSessionManager _sessionManager = CustomerSessionManager.instance;
  SaladovaApiClient get _apiClient => _sessionManager.apiClient;
  Map<String, dynamic>? _activeKitchen;
  String _kitchenName = 'SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)';
  DeliveryConfig _deliveryConfig = const DeliveryConfig();
  double _serviceRadiusKm = DeliveryConfig.defaultDeliveryRadiusKm;
  String? _supportPhone;

  // Delivery Location State
  Map<String, dynamic>? _selectedDeliveryAddress;
  List<Map<String, dynamic>> _savedAddresses = [];
  bool _isDeliveryEligible = true;
  String _deliveryEligibilityMessage = 'Delivery available for Fresh Food & Natural Products.';

  List<WebsiteHeroBannerItem> _desktopHeroBanners = WebsiteHeroBanners.defaults;
  WebsiteFavoritesSectionConfig? _mobileFavoritesConfig;
  bool _hasLiveFavoritesConfig = false;
  List<WebsiteHeroBannerItem> _mobileHeroBanners = WebsiteHeroBanners.mobileDefaults;
  List<CatalogProduct> _catalogProducts = const [];
  List<CatalogCategory> _catalogCategories = const [
    CatalogCategory(
      id: 'cat-salads',
      code: 'SALADS',
      name: 'Salads',
      description: 'Gourmet nutrient-dense superfood salads',
      imageUrl: 'assets/images/categories/salad.jpg',
      displayOrder: 1,
      productCount: 4,
    ),
    CatalogCategory(
      id: 'cat-beverages',
      code: 'BEVERAGES',
      name: 'Beverages',
      description: 'Cold-pressed prebiotic tonics & fresh herbal elixirs',
      imageUrl: 'assets/images/categories/beverages.jpg',
      displayOrder: 2,
      productCount: 2,
    ),
    CatalogCategory(
      id: 'cat-sandwiches',
      code: 'SANDWICHES',
      name: 'Sandwiches',
      description: 'Artisanal sourdough & wholesome multigrain sandwiches',
      imageUrl: 'assets/images/categories/cat_healthy_bowls.png',
      displayOrder: 3,
      productCount: 2,
    ),
    CatalogCategory(
      id: 'cat-byos',
      code: 'BYOS',
      name: 'Build Your Own Salad',
      description: 'Customized chef bowls made with fresh hydroponic greens',
      imageUrl: 'assets/images/categories/byos.jpg',
      displayOrder: 3,
      productCount: 1,
    ),
    CatalogCategory(
      id: 'cat-vinegar',
      code: 'VINEGAR',
      name: 'Natural Vinegar',
      description: 'Raw small-batch living vinegars with the Mother',
      imageUrl: 'assets/images/categories/cat_vinegar.png',
      displayOrder: 1,
      productCount: 1,
      subcategories: ['Coconut Vinegar', 'Fruit Vinegar', 'Wine Vinegar'],
    ),
    CatalogCategory(
      id: 'cat-spices',
      code: 'SPICES',
      name: 'Natural Spices',
      description: 'Single-origin unrefined blossom sugars & artisanal spice blends',
      imageUrl: 'assets/images/categories/cat_spices.png',
      displayOrder: 2,
      productCount: 1,
      subcategories: ['Organic Sugar', 'Artisanal Blends'],
    ),
    CatalogCategory(
      id: 'cat-sauce',
      code: 'SAUCE',
      name: 'Natural Sauce',
      description: 'Artisanal handcrafted savory sauces',
      imageUrl: 'assets/images/categories/cat_sauce.png',
      displayOrder: 3,
      productCount: 1,
    ),
    CatalogCategory(
      id: 'cat-oil',
      code: 'OIL',
      name: 'Natural Oil',
      description: 'Pure cold-pressed virgin cooking oils',
      imageUrl: 'assets/images/categories/cat_oil.png',
      displayOrder: 4,
      productCount: 1,
    ),
  ];

  List<SubscriptionPlanModel> _subscriptionPlans = [];
  List<WellnessGoalModel> _wellnessGoals = [];
  Map<String, dynamic>? _activeSubscription;
  List<Map<String, dynamic>> _activeSubscriptions = [];
  bool _isLoadingSubscriptions = false;
  String? _subscriptionsError;
  Set<String> _savedProductIds = <String>{};
  bool _inSubscriptionWorkflow = false;

  // Staged Cart Items
  final List<CartItem> _cartItems = [];
  final ValueNotifier<int> _headerRevision = ValueNotifier<int>(0);
  bool _isBottomNavVisible = true;
  double _scrollDeltaAccumulator = 0.0;
  late final AnimationController _bottomNavAnimController;
  late final Animation<double> _bottomNavCurve;

  // Global Visibility state simulation for dynamic reflow
  final VisibilityState _heroBannerState = VisibilityState.show;
  final VisibilityState _spicesRootsState = VisibilityState.show;

  @override
  void initState() {
    super.initState();
    _bottomNavAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 280),
      value: 1.0,
    );
    _bottomNavCurve = CurvedAnimation(
      parent: _bottomNavAnimController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    if (_sessionManager.hasAuthenticatedSession) {
      _savedAddresses = [];
      _selectedDeliveryAddress = null;
    } else {
      _savedAddresses = [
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
          'title': 'Manyata Tech Park, Nagavara',
          'flatHouse': 'Block G3, Manyata Business Park',
          'streetLandmark': 'Outer Ring Road, Nagavara',
          'area': 'Nagavara',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'postalCode': '560045',
          'latitude': 13.0480,
          'longitude': 77.6200,
          'isDefault': false,
          'isEligible': true,
          'distanceKm': 4.3,
        },
        {
          'id': 'addr-03',
          'label': 'Other',
          'title': 'Indiranagar 100ft Road',
          'flatHouse': 'Flat 302, Green Glen',
          'streetLandmark': '12th Main, HAL 2nd Stage',
          'area': 'Indiranagar',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'postalCode': '560038',
          'latitude': 12.9719,
          'longitude': 77.6412,
          'isDefault': false,
          'isEligible': false,
          'distanceKm': 7.6,
        },
      ];
      _selectedDeliveryAddress = _savedAddresses.first;
    }

    SaladovaImage.configureApiOriginFromBaseUrl(_apiClient.baseUrl);
    WidgetsBinding.instance.addObserver(this);
    _sessionManager.addListener(_onSessionChanged);
    _heroPageController = PageController();
    _startHeroTimer();
    _loadBackendData();

    final tabParam = Uri.base.queryParameters['tab'];
    if (tabParam == 'byos') {
      _currentNavIndex = 1;
    } else if (tabParam == 'subscriptions') {
      _currentNavIndex = 2;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Uri.base.queryParameters['openByos'] == 'true') {
        _openByosStepper();
      } else if (Uri.base.queryParameters['openPlanner'] == 'true' ||
          Uri.base.queryParameters['openPlannerSuccess'] == 'true') {
        setState(() => _currentNavIndex = 2);
      } else if (Uri.base.queryParameters['openSubscriptionDetail'] == 'true') {
        _openSubscriptionDetail();
      } else if (Uri.base.queryParameters['openCart'] == 'true') {
        _cartItems.add(CartItem(
          id: 'prod-001',
          name: 'Avocado Zest & Quinoa Crunch',
          price: 349.0,
          quantity: 1,
          image: 'assets/images/products/salad_avocado_crunch.png',
          tag: 'HIGH PROTEIN • 26g',
          subtitle: '395 kcal • 350g portion',
        ));
        _openCartSheet();
      } else if (Uri.base.queryParameters['openCheckout'] == 'true' || Uri.base.queryParameters['openSuccess'] == 'true') {
        _cartItems.add(CartItem(
          id: 'prod-001',
          name: 'Avocado Zest & Quinoa Crunch',
          price: 349.0,
          quantity: 1,
          image: 'assets/images/products/salad_avocado_crunch.png',
          tag: 'HIGH PROTEIN • 26g',
          subtitle: '395 kcal • 350g portion',
        ));
        _openCheckoutSheet(initialSuccess: Uri.base.queryParameters['openSuccess'] == 'true');
      }
    });
  }

  void _startHeroTimer() {
    _heroTimer?.cancel();
    _heroTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (_heroPageController.hasClients) {
        final nextPage = (_currentHeroPage + 1) % 4;
        _heroPageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  void _scrollToSection(GlobalKey key) {
    if (_currentNavIndex != 0) {
      setState(() => _currentNavIndex = 0);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = key.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  void _navigateToFreshFoodCategory(String categoryCode, {String initialFilter = 'ALL'}) {
    _setBottomNavVisible(true);
    setState(() {
      _orderCategory = categoryCode.toUpperCase();
      _orderDietFilter = initialFilter;
      _currentNavIndex = 1;
    });
  }

  void _navigateToSaladsCategory({String initialFilter = 'ALL'}) {
    _navigateToFreshFoodCategory('SALADS', initialFilter: initialFilter);
  }

  /// Standalone route navigation preserved for Natural Products
  /// (Natural Vinegar, Natural Spices, Natural Sauce, Natural Oil).
  void _navigateToCategory(String categoryCode, {String? title}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ValueListenableBuilder<int>(
          valueListenable: _headerRevision,
          builder: (ctx, _, __) {
            final isDesktop = MediaQuery.of(ctx).size.width >= 1024;
            return SaladsCategoryScreen(
              products: _catalogProducts,
              categories: _catalogCategories,
              cartItems: _cartItems,
              onAddToCart: _addProductToCart,
              onRemoveCartItem: _removeCartItem,
              onOpenCart: _openCartSheet,
              initialCategory: categoryCode,
              categoryCode: categoryCode,
              categoryTitle: title,
              isEmbedded: false,
              onOpenByosStepper: _openByosStepper,
              savedProductIds: _savedProductIds,
              onToggleSavedProduct: _toggleSavedProduct,
              sharedHeaderBuilder: (headerCtx) => kIsWeb
                  ? _buildWebsiteHeader()
                  : (isDesktop ? _buildDesktopHeader() : _buildMobileTopBar()),
            );
          },
        ),
      ),
    );
  }

  Future<void> _loadBackendData() async {
    try {
      final publicInfo = await _apiClient.getPublicConfigInfo();
      final contact = (publicInfo['contact'] as Map<String, dynamic>?) ?? const {};
      final rawPhone = contact['supportPhone']?.toString().trim();
      if (mounted && rawPhone != null && rawPhone.isNotEmpty) {
        setState(() {
          _supportPhone = rawPhone;
        });
      }
    } catch (_) {}

    try {
      final config = await _apiClient.getDeliveryConfig();
      if (mounted) {
        setState(() {
          _deliveryConfig = config;
          _serviceRadiusKm = config.deliveryRadiusKm;
        });
      }
    } catch (_) {}

    try {
      final kitchen = await _apiClient.getActiveKitchen();
      if (kitchen.isNotEmpty && mounted) {
        setState(() {
          _activeKitchen = kitchen;
          _kitchenName = kitchen['name'] ?? _kitchenName;
          _serviceRadiusKm = _deliveryConfig.deliveryRadiusKm;
        });

        // Validate delivery eligibility for the active selected address (preserving distance checks)
        final lat = (_selectedDeliveryAddress?['latitude'] as num?)?.toDouble() ?? 13.0350;
        final lng = (_selectedDeliveryAddress?['longitude'] as num?)?.toDouble() ?? 77.6620;
        final res = await _apiClient.validateEligibility(lat, lng);
        final data = (res['data'] is Map<String, dynamic>) ? res['data'] : res;
        if (mounted) {
          setState(() {
            _isDeliveryEligible = !_deliveryConfig.deliveryRadiusEnabled
                ? true
                : (data['isEligible'] == true);
            _deliveryEligibilityMessage = data['message'] ?? _deliveryEligibilityMessage;
          });
        }
      }
    } catch (_) {}

    try {
      final results = await Future.wait([
        _apiClient.getCategories(),
        _apiClient.getProducts(),
      ]);
      final catsRaw = results[0];
      final prods = results[1];
      if (mounted) {
        setState(() {
          _catalogCategories = catsRaw
              .map((c) => CatalogCategory.fromJson(c as Map<String, dynamic>))
              .toList();
          _catalogLoadedFromApi = true;
          _catalogProducts = prods
              .map((p) => CatalogProduct.fromApiJson(p as Map<String, dynamic>))
              .toList();
          _lastCatalogSyncAt = DateTime.now();
        });
      }
    } catch (_) {}

    try {
      final heroMap = await _apiClient.getHeroBanners();
      final desktopRaw = heroMap['desktop'] as List<dynamic>?;
      final mobileRaw = heroMap['mobile'] as List<dynamic>?;
      final parsedDesktop = desktopRaw
              ?.whereType<Map<String, dynamic>>()
              .map(WebsiteHeroBannerItem.fromJson)
              .toList() ??
          const <WebsiteHeroBannerItem>[];
      final parsedMobile = mobileRaw
              ?.whereType<Map<String, dynamic>>()
              .map(WebsiteHeroBannerItem.fromJson)
              .toList() ??
          const <WebsiteHeroBannerItem>[];
      if (mounted && (parsedDesktop.isNotEmpty || parsedMobile.isNotEmpty)) {
        setState(() {
          if (parsedDesktop.isNotEmpty) _desktopHeroBanners = parsedDesktop;
          if (parsedMobile.isNotEmpty) _mobileHeroBanners = parsedMobile;
        });
      }
    } catch (_) {}

    try {
      final sections = await _apiClient.getWebsiteSections();
      if (mounted && sections['favorites'] is Map<String, dynamic>) {
        setState(() {
          _mobileFavoritesConfig = WebsiteFavoritesSectionConfig.fromJson(
            sections['favorites'] as Map<String, dynamic>,
          );
          _hasLiveFavoritesConfig = true;
        });
      }
    } catch (_) {}

    try {
      final addons = await _apiClient.getCustomizationAddOns();
      if (addons.isNotEmpty) {
        ProductCustomizationSheet.setLiveAddOns(addons);
      }
    } catch (_) {}

    try {
      final plansRaw = await _apiClient.getSubscriptionPlans();
      if (plansRaw.isNotEmpty && mounted) {
        setState(() {
          _subscriptionPlans = plansRaw
              .map((p) => SubscriptionPlanModel.fromJson(p as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (_) {}

    try {
      final goalsRaw = await _apiClient.getWellnessGoals();
      if (goalsRaw.isNotEmpty && mounted) {
        setState(() {
          _wellnessGoals = goalsRaw
              .map((g) => WellnessGoalModel.fromJson(g as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (_) {}

    await _loadCustomerSubscriptions();
    await _loadCustomerAddresses();
    await _loadSavedProducts();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {});
    if (!_sessionManager.hasAuthenticatedSession) {
      setState(() {
        _activeSubscriptions = [];
        _activeSubscription = null;
        _subscriptionsError = null;
        _isLoadingSubscriptions = false;
        _savedProductIds = <String>{};
      });
    }
  }

  Future<void> _loadCustomerSubscriptions() async {
    if (!_sessionManager.hasAuthenticatedSession) {
      if (mounted) {
        setState(() {
          _activeSubscriptions = [];
          _activeSubscription = null;
          _isLoadingSubscriptions = false;
          _subscriptionsError = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingSubscriptions = true;
        _subscriptionsError = null;
      });
    }

    try {
      final subs = await _apiClient.getCustomerSubscriptions();
      if (!mounted) return;
      final typedSubs = subs.whereType<Map<String, dynamic>>().toList();
      final currentList = typedSubs.where((s) {
        final st = (s['status'] ?? '').toString().toUpperCase();
        return st != 'EXPIRED' && st != 'CANCELLED' && st != 'COMPLETED';
      }).toList();
      setState(() {
        _activeSubscriptions = typedSubs;
        _activeSubscription = currentList.isNotEmpty
            ? currentList.first
            : (typedSubs.isNotEmpty ? typedSubs.first : null);
        _isLoadingSubscriptions = false;
        _subscriptionsError = null;
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingSubscriptions = false;
        _subscriptionsError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingSubscriptions = false;
        _subscriptionsError = 'Unable to load subscriptions right now.';
      });
    }
  }

  Future<void> _loadCustomerAddresses() async {
    if (!_sessionManager.hasAuthenticatedSession) return;
    try {
      final rows = await _apiClient.getCustomerAddresses();
      final mapped = rows.map((raw) {
        final street = (raw['streetLandmark'] ?? '').toString();
        final flat = (raw['flatHouse'] ?? '').toString();
        return {
          ...raw,
          'id': (raw['id'] ?? '').toString(),
          'label': (raw['label'] ?? 'Home').toString(),
          'title': street.isNotEmpty ? street : flat,
          'latitude': double.tryParse(raw['latitude']?.toString() ?? '') ?? 13.0298,
          'longitude': double.tryParse(raw['longitude']?.toString() ?? '') ?? 77.6599,
          'isEligible': true,
        };
      }).toList();
      if (!mounted) return;
      setState(() {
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
      });
      _headerRevision.value++;
    } catch (_) {}
  }

  Future<void> _loadSavedProducts() async {
    if (!_sessionManager.hasAuthenticatedSession) {
      if (mounted) setState(() => _savedProductIds = <String>{});
      return;
    }
    try {
      final rows = await _apiClient.getSavedProducts();
      final nextIds = <String>{};
      for (final row in rows) {
        final pid = row['productId']?.toString();
        if (pid != null && pid.isNotEmpty) nextIds.add(pid);
        final prod = row['product'];
        if (prod is Map<String, dynamic>) {
          final id = prod['id']?.toString();
          final sku = prod['sku']?.toString();
          final name = prod['name']?.toString();
          if (id != null && id.isNotEmpty) nextIds.add(id);
          if (sku != null && sku.isNotEmpty) nextIds.add(sku);
          if (name != null && name.isNotEmpty) nextIds.add(name);
        }
      }
      if (!mounted) return;
      setState(() => _savedProductIds = nextIds);
    } catch (_) {}
  }

  bool _isProductSaved(CatalogProduct product) {
    return _savedProductIds.contains(product.id) ||
        _savedProductIds.contains(product.name);
  }

  Future<void> _toggleSavedProduct(CatalogProduct product, {bool? explicitNextSaved}) async {
    if (!_sessionManager.hasAuthenticatedSession) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in to save products.')),
        );
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const PhoneLoginScreen()),
        );
      }
      return;
    }

    final currentlySaved = _isProductSaved(product);
    final nextSaved = explicitNextSaved ?? !currentlySaved;
    final identifier = product.id.isNotEmpty ? product.id : product.name;

    try {
      if (nextSaved) {
        await _apiClient.saveProduct(identifier);
      } else {
        await _apiClient.removeSavedProduct(identifier);
      }
      await _loadSavedProducts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextSaved
                ? '${product.name} saved to your Account.'
                : '${product.name} removed from Saved.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update saved items: $e')),
      );
    }
  }

  void _openSubscriptionDetail([String? subId]) async {
    String id = subId ?? '';
    if (id.isEmpty && _sessionManager.hasAuthenticatedSession) {
      try {
        final subs = await _apiClient.getCustomerSubscriptions();
        if (subs.isNotEmpty) {
          id = subs[0]['id'].toString();
        }
      } catch (_) {}
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SubscriptionDetailSheet(
        subscriptionId: id,
        apiClient: _apiClient,
        onSubscriptionUpdated: _loadCustomerSubscriptions,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshCatalogIfStale();
    }
  }

  Future<void> _refreshCatalogIfStale() {
    if (_catalogRefreshInFlight != null) return _catalogRefreshInFlight!;
    final last = _lastCatalogSyncAt;
    if (last != null &&
        DateTime.now().difference(last) < _catalogRefreshCooldown) {
      return Future.value();
    }

    final future = () async {
      try {
        final results = await Future.wait([
          _apiClient.getCategories(),
          _apiClient.getProducts(),
        ]);
        final catsRaw = results[0];
        final prodsRaw = results[1];
        if (!mounted) return;
        setState(() {
          _catalogCategories = catsRaw
              .map((c) => CatalogCategory.fromJson(c as Map<String, dynamic>))
              .toList();
          _catalogProducts = prodsRaw
              .map((p) => CatalogProduct.fromApiJson(p as Map<String, dynamic>))
              .toList();
          _catalogLoadedFromApi = true;
          _lastCatalogSyncAt = DateTime.now();
        });
      } catch (_) {
        // Preserve existing catalog state on transient network errors.
      } finally {
        _catalogRefreshInFlight = null;
      }
    }();

    _catalogRefreshInFlight = future;
    return future;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionManager.removeListener(_onSessionChanged);
    _heroTimer?.cancel();
    _heroPageController.dispose();
    _scrollController.dispose();
    _hotPicksScrollController.dispose();
    _naturalProductsScrollController.dispose();
    _searchController.dispose();
    _promoController.dispose();
    _headerRevision.dispose();
    _bottomNavAnimController.dispose();
    super.dispose();
  }

  void _addProductToCart(CatalogProduct product, int quantity) {
    final resolvedSubtitle = product.isNaturalProduct
        ? (product.portion.trim().isNotEmpty
            ? product.portion.trim()
            : product.defaultPackSizeLabel)
        : '${product.calories} kcal • ${product.portion}';

    setState(() {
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
        _cartItems.add(CartItem(
          id: product.id,
          name: product.name,
          price: product.price,
          quantity: quantity,
          image: product.imagePath,
          tag: product.tag,
          subtitle: resolvedSubtitle,
        ));
      }
    });
    _headerRevision.value++;
  }

  void _removeCartItem(CartItem target) {
    setState(() {
      final index = _cartItems.indexWhere(
        (it) =>
            it.id == target.id &&
            it.price == target.price &&
            it.subtitle == target.subtitle,
      );
      if (index >= 0) {
        _cartItems.removeAt(index);
      }
    });
    _headerRevision.value++;
  }

  void _addByosItemToCart(CartItem item) {
    setState(() {
      _cartItems.add(item);
    });
    _headerRevision.value++;
  }

  void _openProductDetail(CatalogProduct product) {
    if (product.isCustomizable) {
      showProductCustomizationSheet(context, product, _addProductToCart);
    } else {
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (_) => ProductDetailSheet(
          product: product,
          onAddToCart: _addProductToCart,
          isSaved: _isProductSaved(product),
          onToggleSave: () => _toggleSavedProduct(product),
        ),
      );
    }
  }

  void _openByosStepper() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ByosStepperSheet(
        onAddByosToCart: _addByosItemToCart,
      ),
    );
  }

  void _openCheckoutSheet({bool initialSuccess = false}) {
    if (ModalRoute.of(context)?.isCurrent != true) {
      Navigator.maybePop(context);
    }
    final subtotal = _cartItems.fold(0.0, (sum, it) => sum + it.total);
    final discount = _isPromoApplied ? (_appliedDiscount > 0 ? _appliedDiscount : subtotal * 0.10) : 0.0;
    final freeThreshold = _deliveryConfig.freeDeliveryThreshold ??
        double.tryParse(_activeKitchen?['freeDeliveryThreshold']?.toString() ?? '499.0') ??
        499.0;
    final baseFee = _deliveryConfig.deliveryChargeAmount;
    final deliveryFee = subtotal >= freeThreshold ? 0.0 : baseFee;
    final gst = (subtotal - discount) * 0.05;
    final grandTotal = (subtotal - discount) + deliveryFee + gst;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => CheckoutSheet(
        items: List.from(_cartItems),
        subtotal: subtotal,
        deliveryFee: deliveryFee,
        discount: discount,
        gst: gst,
        grandTotal: grandTotal,
        couponCode: _appliedCouponCode,
        activeKitchen: _activeKitchen,
        deliveryConfig: _deliveryConfig,
        savedAddresses: _savedAddresses,
        selectedAddress: _selectedDeliveryAddress,
        onSelectAddress: _onSelectAddress,
        apiClient: _apiClient,
        initialOrderSuccess: initialSuccess,
        onOrderPlaced: () {
          setState(() {
            _cartItems.clear();
            _isPromoApplied = false;
            _appliedCouponCode = null;
            _appliedDiscount = 0.0;
            _promoController.clear();
          });
          _headerRevision.value++;
        },
      ),
    );
  }

  void _setBottomNavVisible(bool visible) {
    if (_isBottomNavVisible == visible) return;
    _isBottomNavVisible = visible;
    _scrollDeltaAccumulator = 0.0;
    if (visible) {
      _bottomNavAnimController.forward();
    } else {
      _bottomNavAnimController.reverse();
    }
  }

  bool _handleBodyScrollNotification(ScrollNotification notification) {
    // Only respond to the primary vertical scrollable (ignore nested carousels/sheets)
    if (notification.depth != 0) return false;
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is! ScrollUpdateNotification &&
        notification is! ScrollEndNotification &&
        notification is! OverscrollNotification) {
      return false;
    }

    final metrics = notification.metrics;
    final maxExtent = metrics.maxScrollExtent;
    final pixels = metrics.pixels;

    // 1. Short/non-scrollable pages or top boundary -> keep Bottom Navigation visible
    if (maxExtent <= 24.0 || pixels <= 12.0) {
      _scrollDeltaAccumulator = 0.0;
      _setBottomNavVisible(true);
      return false;
    }

    // 2. End of scrollable content -> automatically slide Bottom Navigation into view
    const bottomRevealThreshold = 6.0;
    if (pixels >= maxExtent - bottomRevealThreshold) {
      _scrollDeltaAccumulator = 0.0;
      _setBottomNavVisible(true);
      return false;
    }

    // 3. Deliberate directional scrolling with hysteresis to prevent micro-jitter flickering
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0.0;
      if (delta.abs() < 0.5) return false;

      if (delta > 0) {
        if (_scrollDeltaAccumulator < 0) _scrollDeltaAccumulator = 0.0;
        _scrollDeltaAccumulator += delta;
        if (_isBottomNavVisible &&
            _scrollDeltaAccumulator > 18.0 &&
            pixels > 24.0) {
          _scrollDeltaAccumulator = 0.0;
          _setBottomNavVisible(false);
        }
      } else {
        if (_scrollDeltaAccumulator > 0) _scrollDeltaAccumulator = 0.0;
        _scrollDeltaAccumulator += delta;
        if (!_isBottomNavVisible && _scrollDeltaAccumulator < -14.0) {
          _scrollDeltaAccumulator = 0.0;
          _setBottomNavVisible(true);
        }
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final hideMobileBottomNav =
        !isDesktop && _currentNavIndex == 2 && _inSubscriptionWorkflow;

    return Scaffold(
      backgroundColor: AppColors.pureWhite, // MANDATORY PURE WHITE CANVAS
      extendBody: !hideMobileBottomNav,
      appBar: kIsWeb
          ? _buildWebsiteHeader()
          : (isDesktop ? _buildDesktopHeader() : _buildMobileTopBar()),
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleBodyScrollNotification,
        child: _buildCurrentTab(isDesktop),
      ),
      bottomNavigationBar: kIsWeb
          ? null
          : (isDesktop
              ? ((_cartItems.isNotEmpty && _currentNavIndex != 2)
                  ? _buildDesktopFloatingCartBar()
                  : null)
              : (hideMobileBottomNav ? null : _buildMobileBottomNav())),
    );
  }

  Widget _buildDesktopFloatingCartBar() {
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSafe + 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SaladovaFloatingCartBar(
            cartItems: _cartItems,
            onTap: _openCartSheet,
            onRemoveItem: _removeCartItem,
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 1. MOBILE TOP BAR — Shared across Home, Order, and Natural Products
  // -------------------------------------------------------------
  PreferredSizeWidget _buildMobileTopBar() {
    return SaladovaSharedMobileTopBar(
      selectedDeliveryAddress: _selectedDeliveryAddress,
      onLocationTap: _openLocationSelectorSheet,
    );
  }

  void _openLocationSelectorSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.82,
            ),
            decoration: const BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Select Delivery Address', style: AppTypography.heading2),
                            const SizedBox(height: 2),
                            Text(
                              'Dispatch: $_kitchenName',
                              style: AppTypography.caption.copyWith(color: AppColors.digitalLavender),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: AppColors.darkCharcoal),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.borderSubtle),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    children: [
                      // GPS Location Option
                      InkWell(
                        onTap: () async {
                          Navigator.pop(ctx);
                          await _useCurrentGpsLocation();
                        },
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.lavenderLight.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.selectedBorder),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.digitalLavender,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.my_location, color: AppColors.pureWhite, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Use Current GPS Location',
                                      style: AppTypography.heading3.copyWith(fontSize: 13),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      'Auto-detect address and check kitchen range',
                                      style: AppTypography.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.digitalLavender),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'SAVED ADDRESSES',
                        style: AppTypography.tagText.copyWith(fontSize: 11, letterSpacing: 0.8, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 8),
                      ..._savedAddresses.map((addr) {
                        final isSelected = _selectedDeliveryAddress?['id'] == addr['id'];
                        final isEligible = !_deliveryConfig.deliveryRadiusEnabled ||
                            _deliveryConfig.isDistanceEligible(
                              (addr['distanceKm'] as num?)?.toDouble(),
                            ) &&
                            (addr['isEligible'] == true);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(
                              color: isSelected ? AppColors.selectedBorder : AppColors.borderSubtle,
                              width: isSelected ? 1.5 : 1.0,
                            ),
                            boxShadow: isSelected ? AppShadows.sm : null,
                          ),
                          child: InkWell(
                            onTap: () {
                              _onSelectAddress(addr);
                              Navigator.pop(ctx);
                            },
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    addr['label'] == 'Work'
                                        ? Icons.business_outlined
                                        : (addr['label'] == 'Home' ? Icons.home_outlined : Icons.place_outlined),
                                    color: isSelected ? AppColors.digitalLavender : AppColors.darkCharcoal,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              addr['label'] ?? 'Address',
                                              style: AppTypography.heading3.copyWith(fontSize: 13),
                                            ),
                                            if (addr['isDefault'] == true) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: AppColors.lavenderLight,
                                                  borderRadius: BorderRadius.circular(3),
                                                ),
                                                child: const Text('DEFAULT', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                                              ),
                                            ],
                                            const Spacer(),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isEligible ? AppColors.electricLime.withValues(alpha: 0.5) : AppColors.error.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                !_deliveryConfig.deliveryRadiusEnabled
                                                    ? '${addr['distanceKm'] ?? '1.2'} km • Deliverable'
                                                    : (isEligible ? '${addr['distanceKm'] ?? '1.2'} km • Eligible' : 'Out of ${_deliveryConfig.deliveryRadiusKm.toInt()}km Range'),
                                                style: TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                  color: isEligible ? AppColors.darkCharcoal : AppColors.error,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${addr['flatHouse']}, ${addr['streetLandmark']}',
                                          style: AppTypography.bodySmall.copyWith(color: AppColors.darkCharcoal),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${addr['area'] ?? addr['city']}, Bengaluru - ${addr['postalCode']}',
                                          style: AppTypography.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                                    color: isSelected ? AppColors.digitalLavender : AppColors.borderSubtle,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add_location_alt_outlined, color: AppColors.digitalLavender, size: 18),
                        label: const Text('Add New Delivery Address', style: TextStyle(color: AppColors.digitalLavender, fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.digitalLavender),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openAddNewAddressDialog();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _onSelectAddress(Map<String, dynamic> addr) async {
    setState(() {
      _selectedDeliveryAddress = addr;
    });
    _headerRevision.value++;

    final lat = (addr['latitude'] as num?)?.toDouble() ?? 13.0298;
    final lng = (addr['longitude'] as num?)?.toDouble() ?? 77.6599;

    try {
      final res = await _apiClient.validateEligibility(lat, lng);
      final data = (res['data'] is Map<String, dynamic>) ? res['data'] : res;
      if (mounted) {
        setState(() {
          _isDeliveryEligible = !_deliveryConfig.deliveryRadiusEnabled
              ? true
              : (data['isEligible'] == true);
          _deliveryEligibilityMessage = data['message'] ?? 'Location verified by cloud kitchen dispatch engine.';
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: _isDeliveryEligible ? AppColors.digitalLavender : AppColors.error,
            duration: const Duration(seconds: 2),
            content: Text(
              _isDeliveryEligible
                  ? 'Delivering to ${addr['title'] ?? addr['flatHouse']}.'
                  : 'Selected address is outside our ${_deliveryConfig.deliveryRadiusKm.toInt()}km delivery radius.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _useCurrentGpsLocation() async {
    const lat = 13.0298;
    const lng = 77.6599;
    try {
      final res = await _apiClient.validateEligibility(lat, lng);
      final data = (res['data'] is Map<String, dynamic>) ? res['data'] : res;
      final isEligible = !_deliveryConfig.deliveryRadiusEnabled
          ? true
          : (data['isEligible'] == true);
      final newGpsAddr = {
        'id': 'addr-gps',
        'label': 'Current Location',
        'title': 'Horamavu, Bengaluru',
        'flatHouse': 'Detected GPS Location (Horamavu Service Corridor)',
        'streetLandmark': 'Near Horamavu Lake Road',
        'area': 'Horamavu',
        'city': 'Bengaluru',
        'postalCode': '560043',
        'latitude': lat,
        'longitude': lng,
        'isDefault': false,
        'isEligible': isEligible,
        'distanceKm': 0.1,
      };

      if (mounted) {
        setState(() {
          _selectedDeliveryAddress = newGpsAddr;
          _isDeliveryEligible = isEligible;
          _deliveryEligibilityMessage = res['message'] ?? 'Location verified by cloud kitchen dispatch engine.';
        });
        _headerRevision.value++;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.digitalLavender,
            content: Text('Delivery location updated to Horamavu, Bengaluru via GPS.'),
          ),
        );
      }
    } catch (_) {}
  }

  void _openAddNewAddressDialog() {
    final flatController = TextEditingController();
    final streetController = TextEditingController();
    final pincodeController = TextEditingController(text: '560043');
    String label = 'Home';

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.pureWhite,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
            title: const Text('Add Delivery Address', style: AppTypography.heading2),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Address Label', style: AppTypography.caption),
                  const SizedBox(height: 6),
                  Row(
                    children: ['Home', 'Work', 'Other'].map((l) {
                      final sel = label == l;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(l),
                          selected: sel,
                          selectedColor: AppColors.digitalLavender,
                          labelStyle: TextStyle(color: sel ? AppColors.pureWhite : AppColors.darkCharcoal, fontWeight: FontWeight.bold),
                          onSelected: (_) => setDialogState(() => label = l),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: flatController,
                    decoration: const InputDecoration(labelText: 'Flat / Villa / House No.'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: streetController,
                    decoration: const InputDecoration(labelText: 'Street / Landmark (Horamavu / Nagavara)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pincodeController,
                    decoration: const InputDecoration(labelText: 'Postal Pincode (e.g. 560043)'),
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.coral),
                onPressed: () async {
                  if (flatController.text.trim().isEmpty || streetController.text.trim().isEmpty) {
                    return;
                  }
                  Map<String, dynamic> newAddr = {
                    'id': 'addr-${DateTime.now().millisecondsSinceEpoch}',
                    'label': label,
                    'title': '${streetController.text.trim()}, Bengaluru',
                    'flatHouse': flatController.text.trim(),
                    'streetLandmark': streetController.text.trim(),
                    'area': 'Horamavu',
                    'city': 'Bengaluru',
                    'state': 'Karnataka',
                    'postalCode': pincodeController.text.trim(),
                    'latitude': 13.0310,
                    'longitude': 77.6610,
                    'isDefault': _savedAddresses.isEmpty,
                    'isEligible': true,
                    'distanceKm': 0.6,
                  };
                  if (_sessionManager.hasAuthenticatedSession) {
                    try {
                      final created = await _apiClient.createCustomerAddress({
                        'label': label,
                        'flatHouse': flatController.text.trim(),
                        'streetLandmark': streetController.text.trim(),
                        'postalCode': pincodeController.text.trim(),
                        'latitude': 13.0310,
                        'longitude': 77.6610,
                        'contactPhone':
                            _sessionManager.profile?.phone ?? '9876543210',
                        'isDefault': _savedAddresses.isEmpty,
                      });
                      if (created['id'] != null) {
                        newAddr = {
                          ...created,
                          'title': created['streetLandmark'] ??
                              streetController.text.trim(),
                          'latitude': double.tryParse(
                                  created['latitude']?.toString() ?? '') ??
                              13.0310,
                          'longitude': double.tryParse(
                                  created['longitude']?.toString() ?? '') ??
                              77.6610,
                          'isEligible': true,
                        };
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Could not save address: $e')),
                        );
                      }
                      return;
                    }
                  }
                  if (!mounted) return;
                  setState(() {
                    _savedAddresses.add(newAddr);
                    _selectedDeliveryAddress = newAddr;
                  });
                  _headerRevision.value++;
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.digitalLavender,
                      content: Text('Address added and set as delivering address: ${newAddr['title']}'),
                    ),
                  );
                },
                child: const Text('Save Address'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _launchSupportCall() async {
    final phone = _supportPhone?.trim();
    if (phone == null || phone.isEmpty) return;
    try {
      await launchUrl(
        Uri(scheme: 'tel', path: phone),
        mode: LaunchMode.platformDefault,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Support phone: $phone')),
        );
      }
    }
  }

  // Dedicated Website-only header (Logo, Support Contact, Location, Cart, Account)
  PreferredSizeWidget _buildWebsiteHeader() {
    final webStore = WebsiteAppStore.instance;
    return PreferredSize(
      preferredSize: const Size.fromHeight(72),
      child: ListenableBuilder(
        listenable: Listenable.merge([webStore, _sessionManager]),
        builder: (ctx, _) {
          return WebsiteHeader(
            selectedDeliveryAddress: webStore.selectedDeliveryAddress,
            cartItemCount: webStore.totalCartCount,
            isAuthenticated: webStore.isAuthenticated,
            supportPhone: webStore.supportPhone,
            onLogoTap: () {
              if (!mounted) return;
              Navigator.of(ctx).popUntil((route) => route.isFirst);
              if (_scrollController.hasClients) {
                _scrollController.animateTo(
                  0,
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOut,
                );
              }
            },
            onLocationTap: () => WebsiteAppStore.showLocationDialog(ctx),
            onSupportTap: () => Navigator.of(ctx).pushNamed('/contact'),
            onCartTap: () => showWebsiteCartOverlay(ctx),
            onAccountTap: () => showWebsiteAccountDrawer(ctx),
          );
        },
      ),
    );
  }

  // 1. DESKTOP HEADER — SALADOVA brand logo, centered clean nav, Sign In.
  PreferredSizeWidget _buildDesktopHeader() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(80),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
        decoration: const BoxDecoration(
          color: AppColors.pureWhite,
          border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
        ),
        child: Row(
          children: [
            // Left: SALADOVA Brand Logo
            GestureDetector(
              onTap: () {
                setState(() => _currentNavIndex = 0);
                _scrollController.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SaladovaImage.asset(
                      'assets/images/logo/saladova_logo.png',
                      height: 38,
                      fit: BoxFit.contain,
                      errorWidget: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.digitalLavender,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: const Text(
                          'SALADOVA',
                          style: TextStyle(
                            color: AppColors.pureWhite,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.0,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.space3),
                    const Text(
                      'Eat Fresh. Live Bold.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Center: Core Primary Navigation Links
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _desktopNavItem('Home', () {
                      setState(() {
                        _currentNavIndex = 0;
                        _inSubscriptionWorkflow = false;
                      });
                      _scrollController.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
                    }, isSelected: _currentNavIndex == 0),
                    const SizedBox(width: AppSpacing.space4),
                    _desktopNavItem('Salads', () => _navigateToSaladsCategory(), isSelected: _currentNavIndex == 1),
                    const SizedBox(width: AppSpacing.space4),
                    _desktopNavItem('Natural Products', () => _scrollToSection(_naturalProductsSectionKey)),
                    const SizedBox(width: AppSpacing.space4),
                    _desktopNavItem('Subscriptions', () {
                      _setBottomNavVisible(true);
                      setState(() {
                        _currentNavIndex = 2;
                        _inSubscriptionWorkflow = false;
                      });
                    }, isSelected: _currentNavIndex == 2),
                    const SizedBox(width: AppSpacing.space4),
                    _desktopNavItem('Account', () {
                      _setBottomNavVisible(true);
                      setState(() {
                        _currentNavIndex = 3;
                        _inSubscriptionWorkflow = false;
                      });
                    }, isSelected: _currentNavIndex == 3),
                  ],
                ),
              ),
            ),

            // Right: Location Selector, Cart Access & Account / Sign In Action
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: _openLocationSelectorSheet,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 16,
                          color: AppColors.brandPurple,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 140),
                          child: Text(
                            _selectedDeliveryAddress?['area']?.toString() ??
                                (_selectedDeliveryAddress?['title'] != null
                                    ? _selectedDeliveryAddress!['title']
                                        .toString()
                                        .split(',')
                                        .first
                                        .trim()
                                    : 'Horamavu'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: _openCartSheet,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.shopping_bag_outlined,
                          size: 16,
                          color: AppColors.darkCharcoal,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _cartItems.isEmpty
                              ? 'Cart'
                              : 'Cart (${_cartItems.fold<int>(0, (sum, item) => sum + item.quantity)})',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ListenableBuilder(
                  listenable: _sessionManager,
                  builder: (context, _) {
                    final isSignedIn = _sessionManager.hasAuthenticatedSession;
                    final label = isSignedIn
                        ? (_sessionManager.profile?.displayName ?? 'My Account')
                        : 'Sign In';
                    return SaladovaPrimaryButton(
                      label: label,
                      onPressed: () {
                        if (isSignedIn) {
                          setState(() {
                            _currentNavIndex = 3;
                            _inSubscriptionWorkflow = false;
                          });
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const PhoneLoginScreen(),
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _desktopNavItem(String label, VoidCallback onTap, {bool isSelected = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppColors.digitalLavender : AppColors.darkCharcoal,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 15,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // FLOATING MOBILE BOTTOM NAVIGATION (Refined Compact Pill Dock + Floating Cart Bar)
  // -------------------------------------------------------------
  Widget _buildMobileBottomNav() {
    if (MediaQuery.of(context).viewInsets.bottom > 0) {
      return const SizedBox.shrink();
    }

    final hasCart = _cartItems.isNotEmpty && _currentNavIndex != 2;
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    const capsuleHeight = 60.0;
    const bottomMargin = 17.0; // Moved 15px downward (was 32.0)
    const cartGap = 10.0;
    const cartBarHeight = 62.0;
    final totalBottomOffset = bottomSafe + bottomMargin;
    final totalGradientHeight = totalBottomOffset +
        capsuleHeight +
        (hasCart ? cartGap + cartBarHeight + 22.0 : 26.0);
    final hiddenTranslationY = (totalBottomOffset + capsuleHeight + 28.0) / capsuleHeight;

    return SizedBox(
      height: totalGradientHeight,
      child: AnimatedBuilder(
        animation: _bottomNavCurve,
        builder: (context, capsuleChild) {
          final animValue = _bottomNavCurve.value.clamp(0.0, 1.0);
          return Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // 1. Bottom White Fade (synced smoothly with animation controller)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: totalGradientHeight,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: hasCart ? 1.0 : animValue,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.75),
                            Colors.white.withValues(alpha: 0.60),
                            Colors.white.withValues(alpha: 0.42),
                            Colors.white.withValues(alpha: 0.22),
                            Colors.white.withValues(alpha: 0.06),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                          stops: const [
                            0.0,
                            0.28,
                            0.52,
                            0.74,
                            0.90,
                            1.0,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Floating Cart Bar (Positioned immediately above floating bottom navigation when cart is non-empty)
              if (hasCart)
                Positioned(
                  bottom: totalBottomOffset + capsuleHeight + cartGap,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: SaladovaFloatingCartBar(
                      cartItems: _cartItems,
                      onTap: _openCartSheet,
                      onRemoveItem: _removeCartItem,
                    ),
                  ),
                ),

              // 3. Floating Capsule Navigation Dock (GPU-accelerated smooth slide without page rebuilds)
              Positioned(
                bottom: totalBottomOffset,
                left: 16,
                right: 16,
                child: IgnorePointer(
                  ignoring: animValue < 0.05,
                  child: FractionalTranslation(
                    translation: Offset(0, (1.0 - animValue) * hiddenTranslationY),
                    child: Opacity(
                      opacity: animValue,
                      child: capsuleChild,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Container(
              height: capsuleHeight,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF272139).withValues(alpha: 0.12),
                    blurRadius: 24,
                    spreadRadius: 0,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: const Color(0xFF500073).withValues(alpha: 0.05),
                    blurRadius: 12,
                    spreadRadius: -2,
                    offset: const Offset(0, 3),
                  ),
                  BoxShadow(
                    color: const Color(0xFF272139).withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _buildFloatingNavItem(
                    index: 0,
                    flex: 7,
                    label: 'Explore',
                  ),
                  _buildFloatingNavItem(
                    index: 1,
                    flex: 6,
                    label: 'Order',
                  ),
                  _buildFloatingNavItem(
                    index: 2,
                    flex: 9,
                    label: 'Subscriptions',
                  ),
                  _buildFloatingNavItem(
                    index: 3,
                    flex: 7,
                    label: 'Account',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingNavItem({
    required int index,
    required int flex,
    required String label,
  }) {
    final isSelected = _currentNavIndex == index;
    final color = isSelected ? const Color(0xFF500073) : const Color(0xFF8E889B);

    return Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.only(
          left: index == 0 ? 0.0 : 2.0,
          right: index == 3 ? 0.0 : 2.0,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              _setBottomNavVisible(true);
              setState(() {
                _currentNavIndex = index;
                _inSubscriptionWorkflow = false;
              });
              if (index == 0 && _scrollController.hasClients) {
                _scrollController.animateTo(
                  0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            },
            borderRadius: BorderRadius.circular(26),
            splashColor: const Color(0xFF500073).withValues(alpha: 0.08),
            highlightColor: Colors.transparent,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              height: 52.0,
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFF0EEF4) : Colors.transparent,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ThinNavIcon(
                    index: index,
                    size: 22.0,
                    color: color,
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 9.4,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: color,
                      letterSpacing: 0.0,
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

  Widget _buildCurrentTab(bool isDesktop) {
    switch (_currentNavIndex) {
      case 0:
        return _buildExploreTab(isDesktop);
      case 1:
        return _buildOrderTab(isDesktop);
      case 2:
        return _buildSubscriptionsTab(isDesktop);
      case 3:
      default:
        return _buildAccountTab(isDesktop);
    }
  }

  // -------------------------------------------------------------
  // HOMEPAGE / EXPLORE TAB (BOLD PREMIUM MOBILE-FIRST REDESIGN)
  // -------------------------------------------------------------
  Widget _buildExploreTab(bool isDesktop) {
    // 1. Featured / Quick Picks Salads
    final quickPickProducts = _catalogProducts.where((p) => p.isFeatured || p.category == 'SALADS' || p.category == 'READY_SALADS').toList();

    return SingleChildScrollView(
      controller: _scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // -------------------------------------------------------
          // B. HERO BANNER / CAROUSEL
          // Web: Dedicated edge-to-edge full-width photographic Website hero
          // Desktop App: full available width, full-bleed presentation
          // Mobile App: comfortable padding, rounded editorial card
          // -------------------------------------------------------
          if (kIsWeb)
            DynamicVisibilityWrapper(
              componentKey: 'homepage.hero_banner',
              state: _heroBannerState,
              child: _buildWebsiteHeroCarousel(isDesktop: isDesktop),
            )
          else if (isDesktop)
            DynamicVisibilityWrapper(
              componentKey: 'homepage.hero_banner',
              state: _heroBannerState,
              child: _buildHeroCarousel(true),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.space4, AppSpacing.space3, AppSpacing.space4, 0),
              child: DynamicVisibilityWrapper(
                componentKey: 'homepage.hero_banner',
                state: _heroBannerState,
                child: _buildHeroCarousel(false),
              ),
            ),

          if (kIsWeb) ...[
            // Website-only centered Full-Screen Favorites showcase
            ListenableBuilder(
              listenable: WebsiteAppStore.instance,
              builder: (ctx, _) => WebsiteFavoritesSection(
                key: _saladsForYouKey,
                config: WebsiteAppStore.instance.favoritesConfig,
                hasLiveSync: WebsiteAppStore.instance.hasSyncedSections,
                onSelectFreshFoodCategory: (catCode) {
                  final upper = catCode.trim().toUpperCase();
                  switch (upper) {
                    case 'SALADS':
                      Navigator.of(ctx).pushNamed('/salads');
                      break;
                    case 'BEVERAGES':
                      Navigator.of(ctx).pushNamed('/beverages');
                      break;
                    case 'SANDWICHES':
                      Navigator.of(ctx).pushNamed('/sandwiches');
                      break;
                    default:
                      Navigator.of(ctx).pushNamed(
                        '/catalog/${Uri.encodeComponent(upper.toLowerCase())}',
                      );
                      break;
                  }
                },
                onSelectByos: () =>
                    Navigator.of(ctx).pushNamed('/build-your-own-salad'),
              ),
            ),

            // Website-only combined two-card Subscription & Build Your Own Salad showcase
            ListenableBuilder(
              listenable: WebsiteAppStore.instance,
              builder: (ctx, _) => WebsiteCampaignCardsSection(
                key: _subscriptionsSectionKey,
                config: WebsiteAppStore.instance.subscriptionBannerConfig,
                onNavigateRoute: (routeName) {
                  Navigator.of(ctx).pushNamed(routeName);
                },
              ),
            ),

            // Website-only Spacious Hot Picks Showcase
            ListenableBuilder(
              listenable: WebsiteAppStore.instance,
              builder: (ctx, _) {
                final store = WebsiteAppStore.instance;
                return WebsiteHotPicksSection(
                  key: _quickPicksKey,
                  config: store.hotPicksConfig,
                  products: store.quickPickSalads,
                  onAddToCart: (p, qty) {
                    store.addProductToCart(p, qty);
                  },
                  onOpenDetail: (p) => Navigator.of(ctx).pushNamed(
                    '/products/${WebsiteAppStore.productSlugFor(p)}',
                  ),
                  isProductSaved: store.isProductSaved,
                  onToggleSave: (p) {
                    if (!store.isAuthenticated) {
                      Navigator.of(ctx).pushNamed('/login');
                    } else {
                      store.toggleSavedProduct(p);
                    }
                  },
                  onExploreAllSalads: () =>
                      Navigator.of(ctx).pushNamed('/salads'),
                );
              },
            ),

            // Website-only Spacious Popular Natural Products Showcase (Categories + Pantry Grid)
            DynamicVisibilityWrapper(
              key: _naturalProductsSectionKey,
              componentKey: 'homepage.spices_roots_shop',
              state: _spicesRootsState,
              child: ListenableBuilder(
                listenable: WebsiteAppStore.instance,
                builder: (ctx, _) {
                  final store = WebsiteAppStore.instance;
                  return WebsiteNaturalProductsShowcase(
                    key: _popularNaturalProductsKey,
                    config: store.naturalProductsConfig,
                    products: store.naturalProducts,
                    onSelectCategory: (code, _) {
                      final lower = code.toLowerCase();
                      final route = (lower == 'vinegar' ||
                              lower == 'spices' ||
                              lower == 'sauce' ||
                              lower == 'oil')
                          ? '/natural-products/$lower'
                          : '/natural-products';
                      Navigator.of(ctx).pushNamed(route);
                    },
                    onAddToCart: (p, qty) {
                      store.addProductToCart(p, qty);
                    },
                    onOpenDetail: (p) => Navigator.of(ctx).pushNamed(
                      '/products/${WebsiteAppStore.productSlugFor(p)}',
                    ),
                    isProductSaved: store.isProductSaved,
                    onToggleSave: (p) {
                      if (!store.isAuthenticated) {
                        Navigator.of(ctx).pushNamed('/login');
                      } else {
                        store.toggleSavedProduct(p);
                      }
                    },
                  );
                },
              ),
            ),

            const WebsitePromotionalBannerSection(),
            const WebsiteHomepageGreenBrandSignature(),
            const WebsiteGlobalFooter(),
          ] else
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 64 : AppSpacing.space4,
                vertical: AppSpacing.space4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.space6),
                  // -------------------------------------------------------
                  // C. CHOOSE YOUR FAVORITES (Mobile App layout preserved untouched)
                  // -------------------------------------------------------
                  _buildSaladsForYouSection(isDesktop),

                  const SizedBox(height: AppSpacing.space8),

                  // -------------------------------------------------------
                  // MOBILE APP SUBSCRIPTION PROMOTIONAL BANNER (untouched)
                  // -------------------------------------------------------
                  _buildSubscriptionPromotionSection(isDesktop),

                  const SizedBox(height: AppSpacing.space8),

                  // -------------------------------------------------------
                  // D. SHOP HEALTHY NATURAL PRODUCTS (Admin-Managed Category Discovery: Vinegar & Spices)
                  // -------------------------------------------------------
                  _buildNaturalProductsSection(isDesktop),

                  const SizedBox(height: AppSpacing.space8),

                  // -------------------------------------------------------
                  // E. QUICK PICKS (Popular Healthy Salads Carousel)
                  // -------------------------------------------------------
                  _buildQuickPicksSection(isDesktop, quickPickProducts),

                  const SizedBox(height: AppSpacing.space8),

                  // -------------------------------------------------------
                  // G. BYOS STUDIO QUICK-LAUNCH CARD
                  // -------------------------------------------------------
                  _buildByosQuickLaunchCard(isDesktop),

                  const SizedBox(height: AppSpacing.space8),

                  // -------------------------------------------------------
                  // POPULAR NATURAL PRODUCTS (Pure & Artisanal Pantry Carousel)
                  // -------------------------------------------------------
                  _buildPopularNaturalProductsSection(isDesktop),

                  SizedBox(height: _cartItems.isNotEmpty ? 174 : 110),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // B1. WEBSITE FULL-WIDTH PHOTOGRAPHIC HERO CAROUSEL
  // -------------------------------------------------------------
  Widget _buildWebsiteHeroCarousel({required bool isDesktop}) {
    final activeBanners = isDesktop ? _desktopHeroBanners : _mobileHeroBanners;
    return WebsiteHeroCarousel(
      banners: activeBanners,
      onBannerAction: _handleWebsiteHeroAction,
    );
  }

  void _handleWebsiteHeroAction(WebsiteHeroActionType action) {
    if (kIsWeb) {
      switch (action) {
        case WebsiteHeroActionType.orderSalads:
          Navigator.of(context).pushNamed('/salads');
          break;
        case WebsiteHeroActionType.orderBeverages:
          Navigator.of(context).pushNamed('/beverages');
          break;
        case WebsiteHeroActionType.shopNaturalProducts:
          _scrollToSection(_naturalProductsSectionKey);
          break;
        case WebsiteHeroActionType.buildYourOwnSalad:
          Navigator.of(context).pushNamed('/build-your-own-salad');
          break;
        case WebsiteHeroActionType.exploreSubscriptions:
          Navigator.of(context).pushNamed('/subscriptions');
          break;
      }
      return;
    }

    switch (action) {
      case WebsiteHeroActionType.orderSalads:
        _navigateToSaladsCategory();
        break;
      case WebsiteHeroActionType.orderBeverages:
        _navigateToFreshFoodCategory('BEVERAGES');
        break;
      case WebsiteHeroActionType.shopNaturalProducts:
        _scrollToSection(_naturalProductsSectionKey);
        break;
      case WebsiteHeroActionType.buildYourOwnSalad:
        _openByosStepper();
        break;
      case WebsiteHeroActionType.exploreSubscriptions:
        _setBottomNavVisible(true);
        setState(() {
          _currentNavIndex = 2;
          _inSubscriptionWorkflow = false;
        });
        break;
    }
  }

  // -------------------------------------------------------------
  // B. HERO IMAGE CAROUSEL WIDGET
  // -------------------------------------------------------------
  Widget _buildHeroCarousel(bool isDesktop) {
    final visibleItems = _mobileHeroBanners.where((b) => b.isVisible).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final sourceItems = visibleItems.isNotEmpty
        ? visibleItems
        : WebsiteHeroBanners.mobileDefaults;
    final slides = sourceItems
        .map(
          (item) => _HeroSlideData(
            tag: item.eyebrow,
            headline: item.headline,
            description: item.subline,
            imagePath: item.imagePath,
            primaryCtaLabel: item.ctaLabel,
            onPrimaryCta: () => _handleWebsiteHeroAction(item.actionType),
            campaignHeadline: item.headline,
            campaignSubline: item.subline,
          ),
        )
        .toList();

    if (isDesktop) {
      return Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: AppColors.pureWhite,
          border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            SizedBox(
              height: 395,
              child: PageView.builder(
                controller: _heroPageController,
                onPageChanged: (idx) => setState(() => _currentHeroPage = idx),
                itemCount: slides.length,
                itemBuilder: (context, index) => _buildDesktopHeroSlide(slides[index]),
              ),
            ),
            Positioned(
              left: 12,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.pureWhite.withValues(alpha: 0.9),
                    side: const BorderSide(color: AppColors.borderSubtle),
                  ),
                  icon: const Icon(Icons.chevron_left, color: AppColors.darkCharcoal, size: 24),
                  onPressed: () {
                    final prev = (_currentHeroPage - 1 + slides.length) % slides.length;
                    _heroPageController.animateToPage(prev, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
                  },
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 0,
              bottom: 0,
              child: Center(
                child: IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.pureWhite.withValues(alpha: 0.9),
                    side: const BorderSide(color: AppColors.borderSubtle),
                  ),
                  icon: const Icon(Icons.chevron_right, color: AppColors.darkCharcoal, size: 24),
                  onPressed: () {
                    final next = (_currentHeroPage + 1) % slides.length;
                    _heroPageController.animateToPage(next, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
                  },
                ),
              ),
            ),
            Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(slides.length, (idx) {
                  final isActive = idx == _currentHeroPage;
                  return GestureDetector(
                    onTap: () => _heroPageController.animateToPage(idx, duration: const Duration(milliseconds: 400), curve: Curves.easeOut),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: isActive ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isActive ? AppColors.digitalLavender : AppColors.borderSubtle,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      );
    }

    // MOBILE HERO: Smooth, consistent 20px corners with antiAliasWithSaveLayer clipping
    const cornerRadius = 20.0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(cornerRadius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cornerRadius),
        clipBehavior: Clip.antiAliasWithSaveLayer,
        child: Stack(
          children: [
            SizedBox(
              height: 225,
              child: PageView.builder(
                controller: _heroPageController,
                onPageChanged: (idx) => setState(() => _currentHeroPage = idx),
                itemCount: slides.length,
                itemBuilder: (context, index) => _buildMobileHeroSlide(slides[index]),
              ),
            ),

            // Slide Indicator Dots — Aligned bottom-left with the headline (left: 24)
            Positioned(
              bottom: 18,
              left: 24,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(slides.length, (idx) {
                  final isActive = idx == _currentHeroPage;
                  return GestureDetector(
                    onTap: () => _heroPageController.animateToPage(
                      idx,
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOut,
                    ),
                    child: Container(
                      margin: const EdgeInsets.only(right: 5),
                      width: isActive ? 20 : 6,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppColors.pureWhite
                            : AppColors.pureWhite.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Subtle border overlay matching exact corner curvature
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(cornerRadius),
                    border: Border.all(color: AppColors.borderSubtle, width: 1.0),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopHeroSlide(_HeroSlideData slide) {
    return Row(
      children: [
        Expanded(
          flex: 6,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(48, 40, 24, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SaladovaNutritionBadge(text: slide.tag),
                const SizedBox(height: AppSpacing.space3),
                Text(
                  slide.headline,
                  style: AppTypography.display1.copyWith(height: 1.15, fontSize: 36),
                ),
                const SizedBox(height: AppSpacing.space3),
                Text(
                  slide.description,
                  style: AppTypography.bodyBase.copyWith(color: AppColors.textMuted),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.space6),
                Wrap(
                  spacing: AppSpacing.space3,
                  runSpacing: AppSpacing.space2,
                  children: [
                    SaladovaPrimaryButton(
                      label: slide.primaryCtaLabel,
                      onPressed: slide.onPrimaryCta,
                    ),
                    if (slide.secondaryCtaLabel != null)
                      OutlinedButton(
                        onPressed: slide.onSecondaryCta,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.digitalLavender, width: 1.5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        ),
                        child: Text(
                          slide.secondaryCtaLabel!,
                          style: const TextStyle(color: AppColors.digitalLavender, fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: Container(
            height: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.space4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              child: SaladovaImage(
                path: slide.imagePath,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileHeroSlide(_HeroSlideData slide) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. High-quality food photography filling the entire hero space
        SaladovaImage(
          path: slide.imagePath,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        ),

        // 2. Subtle, lightweight black overlay across the entire banner image
        Container(
          color: Colors.black.withValues(alpha: 0.28),
        ),

        // 3. TITLE ONLY — Vertically centered around the MIDDLE, left-aligned
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              slide.campaignHeadline,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.5,
                color: AppColors.pureWhite,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.55),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              textAlign: TextAlign.left,
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // -------------------------------------------------------------
  // C. CHOOSE YOUR FAVORITES (Admin-Managed Category Discovery)
  // -------------------------------------------------------------
  Widget _buildSaladsForYouSection(bool isDesktop) {
    final screenWidth = MediaQuery.of(context).size.width;
    final maxDiameter = isDesktop ? 120.0 : (screenWidth < 375 ? 74.0 : 80.0);
    final gapBetweenCircles = isDesktop ? 16.0 : (screenWidth < 375 ? 8.0 : 10.0);
    final fontSize = isDesktop ? 15.0 : 12.0;
    final labelSpacing = isDesktop ? 10.0 : 8.0;

    final liveFav = _hasLiveFavoritesConfig ? _mobileFavoritesConfig : null;
    if (liveFav != null && !liveFav.isVisible) {
      return const SizedBox.shrink();
    }

    final eyebrowText = (liveFav?.eyebrow ?? 'CHOOSE YOUR').trim().isNotEmpty
        ? liveFav!.eyebrow
        : 'CHOOSE YOUR';
    final headingText = (liveFav?.heading ?? 'favorites').trim().isNotEmpty
        ? liveFav!.heading.toLowerCase()
        : 'favorites';

    final List<CatalogCategory> displayCats = [];
    if (liveFav != null) {
      final visibleCards = liveFav.categories.where((c) => c.isVisible).toList()
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      if (visibleCards.isEmpty) {
        return const SizedBox.shrink();
      }
      for (final item in visibleCards) {
        final codeUpper = item.code.trim().toUpperCase();
        final isByos =
            item.destination == WebsiteFavoriteDestination.buildYourOwnSalad ||
                codeUpper == 'BYOS' ||
                codeUpper == 'BUILD_YOUR_OWN_SALAD';
        if (isByos) {
          displayCats.add(
            CatalogCategory(
              id: item.id,
              code: 'BYOS',
              name: item.title.trim().isNotEmpty
                  ? item.title.trim()
                  : 'Build Your Own Salad',
              description: '',
              imageUrl: item.imagePath.trim().isNotEmpty
                  ? item.imagePath.trim()
                  : 'assets/images/categories/byos.jpg',
              displayOrder: item.displayOrder,
              productCount: 0,
            ),
          );
        } else {
          final matchedCat = _catalogCategories.cast<CatalogCategory?>().firstWhere(
                (c) =>
                    (item.categoryId != null && c!.id == item.categoryId) ||
                    c!.code.toUpperCase() == codeUpper,
                orElse: () => null,
              );
          displayCats.add(
            CatalogCategory(
              id: matchedCat?.id ?? item.categoryId ?? item.id,
              code: matchedCat?.code ?? item.code,
              name: matchedCat?.name ?? item.title,
              description: matchedCat?.description ?? '',
              imageUrl: item.imagePath.trim().isNotEmpty
                  ? item.imagePath.trim()
                  : matchedCat?.imageUrl,
              displayOrder: item.displayOrder,
              productCount: matchedCat?.productCount ?? 0,
            ),
          );
        }
      }
    } else {
      // Initial pre-sync state while live categories load
      final favoritesCategories = _catalogCategories.where((c) {
        final code = c.code.toUpperCase();
        return code == 'SALADS' || code == 'BEVERAGES' || code == 'SANDWICHES';
      }).toList();
      displayCats.addAll(favoritesCategories);
      displayCats.add(
        const CatalogCategory(
          id: 'cat-byos',
          code: 'BYOS',
          name: 'Build Your Own Salad',
          description: '',
          imageUrl: 'assets/images/categories/byos.jpg',
          displayOrder: 99,
          productCount: 0,
        ),
      );
    }

    return Column(
      key: _saladsForYouKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. SECTION HEADING — Two-Level Typography
        Text(
          eyebrowText,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: Color(0xFF272139),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          headingText,
          maxLines: 1,
          overflow: TextOverflow.visible,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 48,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.2,
            height: 1.05,
            color: Color(0xFF500073),
          ),
        ),
        const SizedBox(height: AppSpacing.space6),

        // 2. CATEGORY PRESENTATION — 4 circular categories per row, 5th+ wraps to next row
        LayoutBuilder(
          builder: (context, constraints) {
            final slotWidth =
                (constraints.maxWidth - (gapBetweenCircles * 3)) / 4;
            final circleDiameter = math.min(maxDiameter, slotWidth);
            return Wrap(
              spacing: gapBetweenCircles,
              runSpacing: 16.0,
              children: displayCats.map((cat) {
                return SizedBox(
                  width: slotWidth,
                  child: Center(
                    child: _buildCircularCategoryItem(
                      cat,
                      diameter: circleDiameter,
                      fontSize: fontSize,
                      labelSpacing: labelSpacing,
                      thinBorder: true,
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildByosCategoryCard({
    required bool isDesktop,
    required double height,
    required double fontSize,
    required double labelSpacing,
    String title = 'Build Your Own Salad',
    String imagePath = 'assets/images/categories/byos.jpg',
  }) {
    final cornerRadius = height / 2;
    final resolvedImg = imagePath.trim().isNotEmpty
        ? imagePath.trim()
        : 'assets/images/categories/byos.jpg';

    return InkWell(
      onTap: _openByosStepper,
      borderRadius: BorderRadius.circular(cornerRadius),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Wide rectangular image layout with smoothly rounded corners on all four sides
          Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(cornerRadius),
              border: Border.all(
                color: const Color(0xFFE5E7EB),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x18000000),
                  blurRadius: isDesktop ? 12 : 9,
                  spreadRadius: 0,
                  offset: Offset(0, isDesktop ? 3 : 2.5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(cornerRadius),
              child: Container(
                color: AppColors.pureWhite,
                padding: const EdgeInsets.all(2.5),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(cornerRadius > 2.5 ? cornerRadius - 2.5 : cornerRadius),
                  child: SaladovaImage(
                    path: resolvedImg,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: labelSpacing),

          // Display the label Build Your Own Salad neatly
          SizedBox(
            height: 38,
            child: Text(
              title.trim().isNotEmpty ? title : 'Build Your Own Salad',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF272139),
                letterSpacing: -0.2,
                height: 1.15,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircularCategoryItem(
    CatalogCategory cat, {
    required double diameter,
    double fontSize = 16.0,
    double labelSpacing = 12.0,
    bool thinBorder = false,
  }) {
    final isSalads = cat.code == 'SALADS';
    final isBeverages = cat.code == 'BEVERAGES';
    final isSandwiches = cat.code == 'SANDWICHES';
    final isByos = cat.code == 'BYOS' || cat.code == 'BUILD_YOUR_OWN_SALAD';
    final isVinegar = cat.code == 'VINEGAR';
    final isSpices = cat.code == 'SPICES';
    final isSauce = cat.code == 'SAUCE';
    final isOil = cat.code == 'OIL';

    final String imageUrl;
    if (cat.imageUrl != null && cat.imageUrl!.trim().isNotEmpty) {
      imageUrl = cat.imageUrl!.trim();
    } else if (isBeverages) {
      imageUrl = 'assets/images/categories/beverages.jpg';
    } else if (isSalads) {
      imageUrl = 'assets/images/categories/salad.jpg';
    } else if (isSandwiches) {
      imageUrl = 'assets/images/categories/cat_healthy_bowls.png';
    } else if (isByos) {
      imageUrl = 'assets/images/categories/byos.jpg';
    } else if (isVinegar) {
      imageUrl = 'assets/images/categories/cat_vinegar.png';
    } else if (isSpices) {
      imageUrl = 'assets/images/categories/cat_spices.png';
    } else if (isSauce) {
      imageUrl = 'assets/images/categories/cat_sauce.png';
    } else if (isOil) {
      imageUrl = 'assets/images/categories/cat_oil.png';
    } else {
      imageUrl = 'assets/images/categories/salad.jpg';
    }

    final double innerPadding = thinBorder
        ? 1.5
        : (isBeverages || isSandwiches)
            ? 2.5
            : (isSalads
                ? 0.0
                : (isSpices
                    ? (diameter > 100 ? 4.0 : 3.0)
                    : (isByos ? (diameter > 100 ? 4.0 : 3.0) : (diameter > 100 ? 10.0 : 6.0))));

    final String displayName;
    if (isByos) {
      displayName = 'Build Your\nOwn Salad';
    } else if (isSandwiches) {
      displayName = 'Artisanal\nSandwiches';
    } else if (isVinegar) {
      displayName = 'Natural\nVinegar';
    } else if (isSpices) {
      displayName = 'Natural\nSpices';
    } else if (isSauce) {
      displayName = 'Natural\nSauce';
    } else if (isOil) {
      displayName = 'Natural\nOil';
    } else if (cat.name.startsWith('Natural ')) {
      displayName = cat.name.replaceFirst('Natural ', 'Natural\n');
    } else {
      displayName = cat.name;
    }

    return InkWell(
      onTap: () {
        if (isByos) {
          _openByosStepper();
        } else if (isVinegar) {
          _navigateToCategory('VINEGAR', title: 'NATURAL LIVING VINEGARS');
        } else if (isSpices) {
          _navigateToCategory('SPICES', title: 'NATURAL ARTISANAL SPICES');
        } else if (isSauce) {
          _navigateToCategory('SAUCE', title: 'NATURAL ARTISANAL SAUCES');
        } else if (isOil) {
          _navigateToCategory('OIL', title: 'COLD-PRESSED NATURAL OILS');
        } else {
          _navigateToFreshFoodCategory(cat.code);
        }
      },
      borderRadius: BorderRadius.circular(diameter / 2),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Perfect circle with subtle light neutral border (0.8px) & more visible soft shadow around the circle
          Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.pureWhite,
              border: Border.all(
                color: const Color(0xFFE5E7EB),
                width: thinBorder ? 0.6 : 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x18000000),
                  blurRadius: diameter > 100 ? 12 : 9,
                  spreadRadius: 0,
                  offset: Offset(0, diameter > 100 ? 3 : 2.5),
                ),
              ],
            ),
            child: ClipOval(
              child: Container(
                color: AppColors.pureWhite,
                padding: EdgeInsets.all(innerPadding),
                child: innerPadding > 0
                    ? ClipOval(
                        child: SaladovaImage(
                          path: imageUrl,
                          fit: (thinBorder || isSalads || isBeverages)
                              ? BoxFit.cover
                              : BoxFit.contain,
                        ),
                      )
                    : SaladovaImage(
                        path: imageUrl,
                        fit: (thinBorder || isSalads || isBeverages)
                            ? BoxFit.cover
                            : BoxFit.contain,
                      ),
              ),
            ),
          ),
          SizedBox(height: labelSpacing),

          // Category name centered beneath the circular image in Poppins Bold, #272139
          SizedBox(
            height: 38,
            child: Text(
              displayName,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF272139),
                letterSpacing: -0.2,
                height: 1.15,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // E. HOT PICKS (Popular Healthy Salads Carousel)
  // -------------------------------------------------------------
  Widget _buildQuickPicksSection(bool isDesktop, List<CatalogProduct> quickPicks) {
    return Column(
      key: _quickPicksKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. SECTION HEADING — HOT PICKS with Smooth Carousel Navigation Controls
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HOT PICKS',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    fontSize: 20,
                    color: Color(0xFF272139),
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Popular Healthy Salads',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFFF866B),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Circular Left Scroll Arrow Button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (_hotPicksScrollController.hasClients) {
                        final target = (_hotPicksScrollController.offset - 280).clamp(
                          0.0,
                          _hotPicksScrollController.position.maxScrollExtent,
                        );
                        _hotPicksScrollController.animateTo(
                          target,
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFE2DFEC), width: 1.0),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF272139).withValues(alpha: 0.04),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.chevron_left_rounded,
                        size: 20,
                        color: Color(0xFF500073),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Circular Right Scroll Arrow Button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (_hotPicksScrollController.hasClients) {
                        final target = (_hotPicksScrollController.offset + 280).clamp(
                          0.0,
                          _hotPicksScrollController.position.maxScrollExtent,
                        );
                        _hotPicksScrollController.animateTo(
                          target,
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFE2DFEC), width: 1.0),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF272139).withValues(alpha: 0.04),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Color(0xFF500073),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space3),

        // 2. PRODUCT CARDS CAROUSEL — Responsive Horizontal Touch-Swipe + Scroll Controller
        SizedBox(
          height: 385,
          child: ListView.separated(
            controller: _hotPicksScrollController,
            scrollDirection: Axis.horizontal,
            itemCount: quickPicks.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.space3),
            itemBuilder: (context, index) {
              final product = quickPicks[index];
              return _buildQuickPickCard(product);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuickPickCard(CatalogProduct product) {
    return HotPicksProductCard(
      product: product,
      layout: ProductCardLayout.carousel,
      onAddToCart: _addProductToCart,
      onOpenDetail: _openProductDetail,
      onOpenBreakdown: _openIngredientBreakdownSheet,
      isSaved: _isProductSaved(product),
      onToggleSave: () => _toggleSavedProduct(product),
    );
  }

  void _openIngredientBreakdownSheet(CatalogProduct product) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6D1E0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF272139),
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Ingredient & Gram Breakdown',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: Color(0xFF8C869B),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF500073),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${product.totalWeightGrams} g',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFECE8F2)),
            const SizedBox(height: 12),
            if (product.ingredientBreakdown.isNotEmpty)
              ...product.ingredientBreakdown.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFFAFDB0D),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.name,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF272139),
                          ),
                        ),
                      ),
                      Text(
                        '${item.grams} g',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF500073),
                        ),
                      ),
                    ],
                  ),
                );
              })
            else
              ...product.ingredients.map((ing) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFFAFDB0D),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          ing,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF272139),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFECE8F2)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F5FA),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    product.isSpicesRoots || !product.isCustomizable ? 'Pack Size / Volume' : 'Total Serving Weight',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF272139),
                    ),
                  ),
                  Text(
                    product.isSpicesRoots || !product.isCustomizable ? product.portion : '${product.totalWeightGrams} g (100% matched)',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF500073),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF272139),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _catalogLoadedFromApi = false;

  List<CatalogProduct> _collectNaturalProducts() {
    final naturalProds = <CatalogProduct>[];
    final seenIds = <String>{};

    for (final p in _catalogProducts) {
      final matchesNaturalCategory = _catalogCategories.any(
        (c) =>
            c.code.trim().toUpperCase() == p.category.trim().toUpperCase() &&
            c.division == 'NATURAL_PRODUCTS',
      );
      if ((p.isNaturalProduct || matchesNaturalCategory) && seenIds.add(p.id)) {
        naturalProds.add(p);
      }
    }

    return naturalProds;
  }

  // -------------------------------------------------------------
  // POPULAR NATURAL PRODUCTS (Pure & Artisanal Pantry Carousel)
  // -------------------------------------------------------------
  Widget _buildPopularNaturalProductsSection(bool isDesktop) {
    final naturalProds = _collectNaturalProducts();

    if (naturalProds.isEmpty) return const SizedBox.shrink();

    return Column(
      key: _popularNaturalProductsKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. SECTION HEADING — POPULAR NATURAL PRODUCTS with Navigation Controls (Identical to HOT PICKS)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'POPULAR NATURAL PRODUCTS',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      fontSize: 19,
                      height: 1.1,
                      color: Color(0xFF272139),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Pure & Artisanal Pantry',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFFF866B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Circular Left Scroll Arrow Button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (_naturalProductsScrollController.hasClients) {
                        final target = (_naturalProductsScrollController.offset - 280).clamp(
                          0.0,
                          _naturalProductsScrollController.position.maxScrollExtent,
                        );
                        _naturalProductsScrollController.animateTo(
                          target,
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFE2DFEC), width: 1.0),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF272139).withValues(alpha: 0.04),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.chevron_left_rounded,
                        size: 20,
                        color: Color(0xFF500073),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Circular Right Scroll Arrow Button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (_naturalProductsScrollController.hasClients) {
                        final target = (_naturalProductsScrollController.offset + 280).clamp(
                          0.0,
                          _naturalProductsScrollController.position.maxScrollExtent,
                        );
                        _naturalProductsScrollController.animateTo(
                          target,
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFE2DFEC), width: 1.0),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF272139).withValues(alpha: 0.04),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Color(0xFF500073),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space3),

        // 2. PRODUCT CARDS CAROUSEL — Natural content height with consistent alignment
        SingleChildScrollView(
          controller: _naturalProductsScrollController,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < naturalProds.length; i++) ...[
                  NaturalProductCard(
                    product: naturalProds[i],
                    layout: NaturalProductCardLayout.carousel,
                    onAddToCart: _addProductToCart,
                    onOpenDetail: _openProductDetail,
                    isSaved: _isProductSaved(naturalProds[i]),
                    onToggleSave: () => _toggleSavedProduct(naturalProds[i]),
                  ),
                  if (i < naturalProds.length - 1)
                    const SizedBox(width: AppSpacing.space3),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // D. SHOP HEALTHY NATURAL PRODUCTS (Admin-Managed Category Discovery: 4-Column Responsive Grid)
  // -------------------------------------------------------------
  Widget _buildNaturalProductsSection(bool isDesktop) {
    // 1. Collect only the 4 Natural Product categories in exact order:
    // Natural Vinegar, Natural Spices, Natural Sauce, Natural Oil.
    const naturalCodes = ['VINEGAR', 'SPICES', 'SAUCE', 'OIL'];
    final naturalCats = <CatalogCategory>[];
    for (final code in naturalCodes) {
      final match = _catalogCategories
          .where((c) => c.code.trim().toUpperCase() == code)
          .firstOrNull;
      if (match != null) {
        naturalCats.add(match);
      }
    }

    if (naturalCats.isEmpty) return const SizedBox.shrink();

    return DynamicVisibilityWrapper(
      key: _naturalProductsSectionKey,
      componentKey: 'homepage.spices_roots_shop',
      state: _spicesRootsState,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. SECTION HEADING — Three-Line Typography
          // Line 1: "SHOP HEALTHY" in dark charcoal (#272139), Poppins Bold, 13px
          const Text(
            'SHOP HEALTHY',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: Color(0xFF272139),
            ),
          ),
          // Line 2: "natural" in exact #afdb0d, Poppins Black 900, 48px, tight tracking -1.2, height 1.05
          const Text(
            'natural',
            maxLines: 1,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 48,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.2,
              height: 1.05,
              color: Color(0xFFafdb0d),
            ),
          ),
          const SizedBox(height: 4),
          // Line 3: "PRODUCTS" in dark charcoal (#272139), Poppins Bold, 13px
          const Text(
            'PRODUCTS',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: Color(0xFF272139),
            ),
          ),
          const SizedBox(height: AppSpacing.space6),

          // 2. CATEGORY PRESENTATION — 4-Column Responsive Circular Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.maxWidth;
              // Responsive: 4 columns on mobile & desktop, 3 columns if narrower than 340px
              final columns = availableWidth >= 340 ? 4 : 3;
              final itemWidth = availableWidth / columns;
              final circleDiameter = isDesktop ? 96.0 : (itemWidth * 0.82).clamp(64.0, 78.0);
              final fontSize = isDesktop ? 13.0 : 12.0;

              final rows = <List<CatalogCategory>>[];
              for (var i = 0; i < naturalCats.length; i += columns) {
                final end = (i + columns < naturalCats.length) ? i + columns : naturalCats.length;
                rows.add(naturalCats.sublist(i, end));
              }

              return Column(
                children: rows.map((row) {
                  final isLastRow = row == rows.last;
                  return Padding(
                    padding: EdgeInsets.only(bottom: isLastRow ? 0 : 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int i = 0; i < columns; i++)
                          if (i < row.length)
                            Expanded(
                              child: Center(
                                child: _buildCircularCategoryItem(
                                  row[i],
                                  diameter: circleDiameter,
                                  fontSize: fontSize,
                                  labelSpacing: 8.0,
                                ),
                              ),
                            )
                          else
                            const Expanded(child: SizedBox.shrink()),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }



  // -------------------------------------------------------------
  // F. SUBSCRIPTION PROMOTION: MAKE HEALTHY EATING A HABIT
  // -------------------------------------------------------------
  // COMPACT 16:9 PREMIUM SUBSCRIPTION PROMOTIONAL BANNER
  // Placed immediately below CHOOSE YOUR FAVORITES and above SHOP HEALTHY NATURAL PRODUCTS
  // -------------------------------------------------------------
  Widget _buildSubscriptionPromotionSection(bool isDesktop) {
    const limeAccent = Color(0xFFAFDB0D);
    const coralCta = Color(0xFFFF866B);

    final bannerContent = AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Completely New Brand Campaign Food Photography Background
            const SaladovaImage.asset(
              'assets/images/subscriptions/subscription_campaign_banner.png',
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),

            // 2. Premium Dark Editorial Gradient Overlay for Pristine Contrast
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF272139).withValues(alpha: 0.52),
                    const Color(0xFF1B0B24).withValues(alpha: 0.74),
                  ],
                ),
              ),
            ),

            // 3. Left-Aligned Content Directly Over the Banner Image
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Biggest text: SUBSCRIBE (Bold, ~double the size of HEALTHIER)
                  const Text(
                    'SUBSCRIBE',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: Color(0xFFFFFFFF),
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 3),

                  // 2. TO A HEALTHIER LIFESTYLE (Next line, existing font size & green accent)
                  const Text.rich(
                    TextSpan(
                      text: 'TO A ',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: Color(0xFFFFFFFF),
                      ),
                      children: [
                        TextSpan(
                          text: 'HEALTHIER LIFESTYLE',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.2,
                            color: limeAccent,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.left,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),

                  // 3. Description (Left-aligned beneath the heading)
                  const Text(
                    'Fresh meals. Flexible plans. A healthier everyday routine.',
                    textAlign: TextAlign.left,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.1,
                      color: Color(0xFFFFFFFF),
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 4. CTA Button: SUBSCRIBE NOW → (Left-aligned beneath heading)
                  InkWell(
                    onTap: () {
                      _setBottomNavVisible(true);
                      setState(() {
                        _currentNavIndex = 2;
                        _inSubscriptionWorkflow = false;
                      });
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      decoration: BoxDecoration(
                        color: coralCta,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SUBSCRIBE NOW',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: Color(0xFFFFFFFF),
                            ),
                          ),
                          SizedBox(width: 5),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: Color(0xFFFFFFFF),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      key: _subscriptionsSectionKey,
      width: double.infinity,
      child: isDesktop
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: bannerContent,
              ),
            )
          : bannerContent,
    );
  }

  // -------------------------------------------------------------
  // G. BUILD YOUR OWN SALAD (BYOS) PROMOTIONAL BANNER
  // -------------------------------------------------------------
  Widget _buildByosQuickLaunchCard(bool isDesktop) {
    const limeAccent = Color(0xFFAFDB0D);
    const coralCta = Color(0xFFFF866B);

    final bannerContent = AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Completely New, Colourful Salad-Preparation Image
            const SaladovaImage.asset(
              'assets/images/products/byos_colourful_prep_banner.png',
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),

            // 2. Subtle Dark Editorial Overlay (ensures white text remains readable while keeping colourful salad visible)
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    const Color(0xFF1D172A).withValues(alpha: 0.68),
                    const Color(0xFF1D172A).withValues(alpha: 0.45),
                    const Color(0xFF1D172A).withValues(alpha: 0.22),
                  ],
                  stops: const [0.0, 0.50, 1.0],
                ),
              ),
            ),

            // 3. Left-Aligned Content
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 32 : 18,
                vertical: isDesktop ? 22 : 10,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Pre-header eyebrow tag
                  Text(
                    'LIVE CUSTOM STUDIO',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: isDesktop ? 12 : 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: limeAccent,
                      height: 1.0,
                    ),
                  ),
                  SizedBox(height: isDesktop ? 5 : 2),

                  // Headline: Bold, prominent white typography
                  Text(
                    'BUILD YOUR\nOWN SALAD',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: isDesktop ? 26 : 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.4,
                      color: const Color(0xFFFFFFFF),
                      height: 1.08,
                    ),
                  ),
                  SizedBox(height: isDesktop ? 6 : 3),

                  // Supporting description: entire text displayed, no truncation, no dots
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isDesktop ? 480 : 285),
                    child: Text(
                      'Craft your customized chef bowl from fresh greens, lean protein, crunch & prebiotic dressing.',
                      textAlign: TextAlign.left,
                      maxLines: 4,
                      softWrap: true,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: isDesktop ? 12.5 : 9.5,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0.1,
                        color: const Color(0xFFFFFFFF),
                        height: 1.25,
                      ),
                    ),
                  ),
                  SizedBox(height: isDesktop ? 14 : 8),

                  // CTA Button: BUILD YOUR OWN SALAD
                  InkWell(
                    onTap: _openByosStepper,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isDesktop ? 18 : 14,
                        vertical: isDesktop ? 9 : 7,
                      ),
                      decoration: BoxDecoration(
                        color: coralCta,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'BUILD YOUR OWN SALAD',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: isDesktop ? 11.5 : 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: isDesktop ? 14 : 12,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      key: _byosSectionKey,
      width: double.infinity,
      child: isDesktop
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: bannerContent,
              ),
            )
          : bannerContent,
    );
  }

  // -------------------------------------------------------------
  // FOOTER (Removed redundant technical/brand text block)
  // -------------------------------------------------------------
  Widget _buildBrandAssuranceFooter(bool isDesktop) => const SizedBox.shrink();

  // -------------------------------------------------------------
  // TAB 1: ORDER TAB (Connected to Unified Fresh Food Listing)
  // -------------------------------------------------------------
  Widget _buildOrderTab(bool isDesktop) {
    return SaladsCategoryScreen(
      products: _catalogProducts,
      categories: _catalogCategories,
      cartItems: _cartItems,
      onAddToCart: _addProductToCart,
      onRemoveCartItem: _removeCartItem,
      onOpenCart: _openCartSheet,
      initialCategory: _orderCategory,
      initialDietFilter: _orderDietFilter,
      isEmbedded: true,
      onOpenByosStepper: _openByosStepper,
      onCategoryChanged: (category) => _orderCategory = category,
      onDietFilterChanged: (filter) => _orderDietFilter = filter,
      savedProductIds: _savedProductIds,
      onToggleSavedProduct: _toggleSavedProduct,
    );
  }

  // -------------------------------------------------------------
  // TAB 2: SUBSCRIPTIONS TAB
  // -------------------------------------------------------------
  Widget _buildSubscriptionsTab(bool isDesktop) {
    if (!_inSubscriptionWorkflow) {
      return MySubscriptionsLandingView(
        activeSubscriptions: _activeSubscriptions,
        isLoading: _isLoadingSubscriptions,
        errorMessage: _subscriptionsError,
        onRetry: _loadCustomerSubscriptions,
        isDesktop: isDesktop,
        onGetSubscription: () {
          _setBottomNavVisible(true);
          setState(() {
            _inSubscriptionWorkflow = true;
          });
        },
        onManageSubscription: (subId) => _openSubscriptionDetail(subId),
      );
    }

    return SubscriptionWorkflowView(
      catalogProducts: _catalogProducts,
      savedAddresses: _savedAddresses,
      selectedAddress: _selectedDeliveryAddress,
      onAddNewAddress: (newAddr) {
        setState(() {
          _savedAddresses.add(newAddr);
          _selectedDeliveryAddress = newAddr;
        });
      },
      activeSubscription: _activeSubscription,
      onManageActiveSubscription:
          _activeSubscription != null ? () => _openSubscriptionDetail() : null,
      onBackToLanding: () {
        _setBottomNavVisible(true);
        setState(() {
          _inSubscriptionWorkflow = false;
        });
      },
      apiClient: _apiClient,
      deliveryConfig: _deliveryConfig,
      isDesktop: isDesktop,
    );
  }

  void _openSubscriptionsFromAccount(bool isDesktop) {
    bool inWorkflow = false;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => StatefulBuilder(
          builder: (ctx, setRouteState) {
            return Scaffold(
              backgroundColor: AppColors.pureWhite,
              appBar: AppBar(
                backgroundColor: AppColors.pureWhite,
                surfaceTintColor: AppColors.pureWhite,
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: IconButton(
                    icon: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 19,
                        color: AppColors.darkCharcoal,
                      ),
                    ),
                    onPressed: () {
                      if (inWorkflow) {
                        setRouteState(() => inWorkflow = false);
                      } else {
                        Navigator.of(routeCtx).maybePop();
                      }
                    },
                  ),
                ),
                title: Text(
                  inWorkflow ? 'Build Your Subscription' : 'My Subscriptions',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkCharcoal,
                  ),
                ),
                bottom: const PreferredSize(
                  preferredSize: Size.fromHeight(1),
                  child: Divider(height: 1, color: AppColors.borderSubtle),
                ),
              ),
              body: SafeArea(
                child: !inWorkflow
                    ? MySubscriptionsLandingView(
                        activeSubscriptions: _activeSubscriptions,
                        isLoading: _isLoadingSubscriptions,
                        errorMessage: _subscriptionsError,
                        onRetry: () async {
                          await _loadCustomerSubscriptions();
                          setRouteState(() {});
                        },
                        isDesktop: isDesktop,
                        onGetSubscription: () {
                          setRouteState(() => inWorkflow = true);
                        },
                        onManageSubscription: (subId) =>
                            _openSubscriptionDetail(subId),
                      )
                    : SubscriptionWorkflowView(
                        catalogProducts: _catalogProducts,
                        savedAddresses: _savedAddresses,
                        selectedAddress: _selectedDeliveryAddress,
                        onAddNewAddress: (newAddr) {
                          setState(() {
                            _savedAddresses.add(newAddr);
                            _selectedDeliveryAddress = newAddr;
                          });
                        },
                        activeSubscription: _activeSubscription,
                        onManageActiveSubscription: _activeSubscription != null
                            ? () => _openSubscriptionDetail()
                            : null,
                        onBackToLanding: () {
                          setRouteState(() => inWorkflow = false);
                        },
                        apiClient: _apiClient,
                        deliveryConfig: _deliveryConfig,
                        isDesktop: isDesktop,
                      ),
              ),
            );
          },
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB 3: ACCOUNT TAB
  // -------------------------------------------------------------
  Widget _buildAccountTab(bool isDesktop) {
    final activeSubCount = _activeSubscriptions.where((s) {
      final st = (s['status'] ?? '').toString().toUpperCase();
      return st != 'EXPIRED' && st != 'CANCELLED' && st != 'COMPLETED';
    }).length;

    return AccountTabView(
      sessionManager: _sessionManager,
      isDesktop: isDesktop,
      hasFloatingCartBar: _cartItems.isNotEmpty,
      activeSubscriptionCount: activeSubCount,
      savedCount: _savedProductIds.length,
      selectedAddressId: _selectedDeliveryAddress?['id']?.toString(),
      deliveryConfig: _deliveryConfig,
      catalogProducts: _catalogProducts,
      savedProductIds: _savedProductIds,
      onOpenSubscriptions: () => _openSubscriptionsFromAccount(isDesktop),
      onStartShopping: () {
        _setBottomNavVisible(true);
        setState(() {
          _orderCategory = 'SALADS';
          _currentNavIndex = 1;
          _inSubscriptionWorkflow = false;
        });
      },
      onExploreProducts: () {
        _setBottomNavVisible(true);
        setState(() {
          _currentNavIndex = 0;
          _inSubscriptionWorkflow = false;
        });
      },
      onAddToCart: _addProductToCart,
      onSavedChanged: (product, nextSaved) =>
          _toggleSavedProduct(product, explicitNextSaved: nextSaved),
      onAddressesSynced: (nextList) {
        if (!mounted) return;
        setState(() {
          _savedAddresses = nextList;
          if (nextList.isNotEmpty) {
            final currentId = _selectedDeliveryAddress?['id']?.toString();
            _selectedDeliveryAddress = nextList.firstWhere(
              (a) => a['id'] == currentId,
              orElse: () => nextList.firstWhere(
                (a) => a['isDefault'] == true,
                orElse: () => nextList.first,
              ),
            );
          } else {
            _selectedDeliveryAddress = null;
          }
        });
        _headerRevision.value++;
      },
      onSelectActiveAddress: _onSelectAddress,
    );
  }

  void _openCartSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => CartSheet(
        cartItems: _cartItems,
        cartRevision: _headerRevision,
        deliveryConfig: _deliveryConfig,
        activeKitchen: _activeKitchen,
        promoController: _promoController,
        isPromoApplied: _isPromoApplied,
        appliedDiscount: _appliedDiscount,
        apiClient: _apiClient,
        onCartMutated: () {
          setState(() {});
          _headerRevision.value++;
        },
        onPromoUpdated: ({
          required bool applied,
          String? code,
          required double discount,
        }) {
          setState(() {
            _isPromoApplied = applied;
            _appliedCouponCode = code;
            _appliedDiscount = discount;
          });
          _headerRevision.value++;
        },
        onExploreMenu: () {
          Navigator.pop(ctx);
          setState(() => _currentNavIndex = 0);
        },
        onProceedToCheckout: _openCheckoutSheet,
      ),
    );
  }
}

// -------------------------------------------------------------
// HELPER MODELS & WIDGETS
// -------------------------------------------------------------
class _HeroSlideData {
  final String tag;
  final String headline;
  final String description;
  final String imagePath;
  final String primaryCtaLabel;
  final VoidCallback onPrimaryCta;
  final String? secondaryCtaLabel;
  final VoidCallback? onSecondaryCta;
  final String campaignHeadline;
  final String campaignSubline;

  const _HeroSlideData({
    required this.tag,
    required this.headline,
    required this.description,
    required this.imagePath,
    required this.primaryCtaLabel,
    required this.onPrimaryCta,
    this.secondaryCtaLabel,
    this.onSecondaryCta,
    required this.campaignHeadline,
    required this.campaignSubline,
  });
}

/// Delicate thin-outline navigation icon retaining the exact shapes of Explore, Order,
/// Subscriptions, and Account with a consistent light 1.1px stroke weight.
class _ThinNavIcon extends StatelessWidget {
  final int index;
  final double size;
  final Color color;

  const _ThinNavIcon({
    required this.index,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _ThinNavIconPainter(index: index, color: color),
    );
  }
}

class _ThinNavIconPainter extends CustomPainter {
  final int index;
  final Color color;

  const _ThinNavIconPainter({
    required this.index,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    switch (index) {
      case 0:
        // Explore: Compass outline circle + tilted diamond needle
        canvas.drawCircle(Offset(w * 0.50, h * 0.50), w * 0.38, paint);
        final needle = Path()
          ..moveTo(w * 0.66, h * 0.34)
          ..lineTo(w * 0.55, h * 0.55)
          ..lineTo(w * 0.34, h * 0.66)
          ..lineTo(w * 0.45, h * 0.45)
          ..close();
        canvas.drawPath(needle, paint);
        break;

      case 1:
        // Order: Shopping bag outline + curved top handle arch
        final bagBody = RRect.fromRectAndRadius(
          Rect.fromLTRB(w * 0.18, h * 0.31, w * 0.82, h * 0.86),
          const Radius.circular(2.5),
        );
        canvas.drawRRect(bagBody, paint);
        final handle = Path()
          ..moveTo(w * 0.35, h * 0.31)
          ..cubicTo(w * 0.35, h * 0.12, w * 0.65, h * 0.12, w * 0.65, h * 0.31);
        canvas.drawPath(handle, paint);
        break;

      case 2:
        // Subscriptions: Calendar outline with repeat arrow badge
        canvas.drawLine(Offset(w * 0.34, h * 0.14), Offset(w * 0.34, h * 0.23), paint);
        canvas.drawLine(Offset(w * 0.64, h * 0.14), Offset(w * 0.64, h * 0.23), paint);
        canvas.drawLine(Offset(w * 0.18, h * 0.37), Offset(w * 0.78, h * 0.37), paint);

        final calFrame = Path()
          ..moveTo(w * 0.46, h * 0.78)
          ..lineTo(w * 0.23, h * 0.78)
          ..quadraticBezierTo(w * 0.18, h * 0.78, w * 0.18, h * 0.73)
          ..lineTo(w * 0.18, h * 0.28)
          ..quadraticBezierTo(w * 0.18, h * 0.23, w * 0.23, h * 0.23)
          ..lineTo(w * 0.73, h * 0.23)
          ..quadraticBezierTo(w * 0.78, h * 0.23, w * 0.78, h * 0.28)
          ..lineTo(w * 0.78, h * 0.48);
        canvas.drawPath(calFrame, paint);

        final cx = w * 0.67;
        final cy = h * 0.69;
        final r = w * 0.155;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, cy), radius: r),
          0.08 * math.pi,
          1.62 * math.pi,
          false,
          paint,
        );
        final ex = cx + r * math.cos(1.70 * math.pi);
        final ey = cy + r * math.sin(1.70 * math.pi);
        final arrowTip = Path()
          ..moveTo(ex - w * 0.085, ey - h * 0.015)
          ..lineTo(ex, ey)
          ..lineTo(ex - w * 0.025, ey + h * 0.085);
        canvas.drawPath(arrowTip, paint);
        break;

      case 3:
      default:
        // Account: Outlined head circle + rounded shoulder contour
        canvas.drawCircle(Offset(w * 0.50, h * 0.33), w * 0.16, paint);
        final shoulders = Path()
          ..moveTo(w * 0.24, h * 0.84)
          ..quadraticBezierTo(w * 0.19, h * 0.84, w * 0.19, h * 0.79)
          ..cubicTo(w * 0.19, h * 0.60, w * 0.81, h * 0.60, w * 0.81, h * 0.79)
          ..quadraticBezierTo(w * 0.81, h * 0.84, w * 0.76, h * 0.84)
          ..close();
        canvas.drawPath(shoulders, paint);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _ThinNavIconPainter oldDelegate) =>
      oldDelegate.index != index || oldDelegate.color != color;
}
