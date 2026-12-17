import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/cart_item.dart';
import '../../models/catalog_item.dart';
import '../../services/website_app_store.dart';
import '../../widgets/web/website_page_shell.dart';
class CustomizationAddOnItem {
  final String id;
  final String name;
  final String categoryKey;
  final String websiteSubCategory;
  final int grams;
  final double price;
  final String imagePath;
  final bool isVeg;

  const CustomizationAddOnItem({
    required this.id,
    required this.name,
    required this.categoryKey,
    this.websiteSubCategory = 'FRESH_VEGGIES',
    required this.grams,
    required this.price,
    required this.imagePath,
    this.isVeg = true,
  });
}

class _ToppingCategoryMeta {
  final String key;
  final String label;
  final String thumbImage;

  const _ToppingCategoryMeta(this.key, this.label, this.thumbImage);
}

/// Premium image-led Website Product Detail Page (`/products/:slug`).
/// Features a prominent main product showcase, nutrition & ingredient breakdowns,
/// pack-size variants, 10-category multi-row Add Toppings studio with real prices,
/// and live total calculation.
class WebsiteProductDetailPage extends StatefulWidget {
  final String slug;
  final CatalogProduct? initialProduct;

  const WebsiteProductDetailPage({
    super.key,
    required this.slug,
    this.initialProduct,
  });

  @override
  State<WebsiteProductDetailPage> createState() =>
      _WebsiteProductDetailPageState();
}

class _WebsiteProductDetailPageState extends State<WebsiteProductDetailPage> {
  int _quantity = 1;
  NaturalPackSizeOption? _selectedPackSize;
  String? _initializedProductId;
  String _activeToppingCategory = 'ALL';
  final Map<String, int> _addOnCounts = {};

  static const List<_ToppingCategoryMeta> _toppingCategories = [
    _ToppingCategoryMeta(
      'FRESH_VEGGIES',
      'Fresh Veggies',
      'assets/images/ingredients/addon_broccoli.webp',
    ),
    _ToppingCategoryMeta(
      'ROASTED_CHARRED',
      'Roasted & Charred',
      'assets/images/ingredients/addon_zucchini.webp',
    ),
    _ToppingCategoryMeta(
      'SUNDRIED_DRIED',
      'Sun-Dried & Dried',
      'assets/images/ingredients/addon_sundried_tomatoes.webp',
    ),
    _ToppingCategoryMeta(
      'POULTRY_MEATS',
      'Poultry & Savory',
      'assets/images/ingredients/addon_roasted_chicken.webp',
    ),
    _ToppingCategoryMeta(
      'EGGS_PANEER',
      'Eggs & Paneer',
      'assets/images/ingredients/addon_boiled_egg.webp',
    ),
    _ToppingCategoryMeta(
      'ARTISAN_CHEESE',
      'Artisan Cheeses',
      'assets/images/ingredients/addon_parmesan.webp',
    ),
    _ToppingCategoryMeta(
      'AVOCADO_TROPICAL',
      'Avocado & Grilled Fruit',
      'assets/images/ingredients/addon_avocado.webp',
    ),
    _ToppingCategoryMeta(
      'ORCHARD_FRUITS',
      'Orchard & Citrus',
      'assets/images/ingredients/addon_orange.webp',
    ),
    _ToppingCategoryMeta(
      'HERB_SALSA_DIPS',
      'Salsa & Herb Dips',
      'assets/images/ingredients/addon_salsa.webp',
    ),
    _ToppingCategoryMeta(
      'CREAMY_SPICY_DRESSINGS',
      'Creamy & Spicy Dips',
      'assets/images/ingredients/addon_yogurt_dip.webp',
    ),
  ];

  static const Map<String, String> _subCategoryByAddOnId = {
    'top-broccoli': 'FRESH_VEGGIES',
    'top-cherry-tomatoes': 'FRESH_VEGGIES',
    'top-sweet-corn': 'FRESH_VEGGIES',
    'top-zucchini': 'ROASTED_CHARRED',
    'top-caramelised-onion': 'ROASTED_CHARRED',
    'top-roasted-garlic': 'ROASTED_CHARRED',
    'top-sundried-tomatoes': 'SUNDRIED_DRIED',
    'top-apricots': 'SUNDRIED_DRIED',
    'prot-roasted-chicken': 'POULTRY_MEATS',
    'prot-chicken-salami': 'POULTRY_MEATS',
    'prot-boiled-egg': 'EGGS_PANEER',
    'prot-cottage-cheese': 'EGGS_PANEER',
    'chs-cheddar': 'ARTISAN_CHEESE',
    'chs-parmesan': 'ARTISAN_CHEESE',
    'chs-grilled-cottage': 'ARTISAN_CHEESE',
    'frt-avocado': 'AVOCADO_TROPICAL',
    'frt-pineapple': 'AVOCADO_TROPICAL',
    'frt-orange': 'ORCHARD_FRUITS',
    'frt-apple': 'ORCHARD_FRUITS',
    'frt-grapes': 'ORCHARD_FRUITS',
    'dip-salsa': 'HERB_SALSA_DIPS',
    'dip-veg-dip': 'HERB_SALSA_DIPS',
    'dip-chimichurri': 'HERB_SALSA_DIPS',
    'dip-yogurt-dip': 'CREAMY_SPICY_DRESSINGS',
    'dip-jalapeno': 'CREAMY_SPICY_DRESSINGS',
    'dip-lemon-honey': 'CREAMY_SPICY_DRESSINGS',
  };

  // Exact full customization catalog matching ProductCustomizationSheet._allAddOns
  static const List<CustomizationAddOnItem> _allAddOns = [
    // 1. Extra Toppings
    CustomizationAddOnItem(
      id: 'top-broccoli',
      name: 'Broccoli',
      categoryKey: 'TOPPINGS',
      grams: 50,
      price: 35.0,
      imagePath: 'assets/images/ingredients/addon_broccoli.webp',
    ),
    CustomizationAddOnItem(
      id: 'top-cherry-tomatoes',
      name: 'Cherry Tomatoes',
      categoryKey: 'TOPPINGS',
      grams: 40,
      price: 30.0,
      imagePath: 'assets/images/ingredients/addon_cherry_tomatoes.webp',
    ),
    CustomizationAddOnItem(
      id: 'top-sweet-corn',
      name: 'Masala Sweet Corn',
      categoryKey: 'TOPPINGS',
      grams: 50,
      price: 30.0,
      imagePath: 'assets/images/ingredients/addon_sweet_corn.webp',
    ),
    CustomizationAddOnItem(
      id: 'top-zucchini',
      name: 'Grilled Zucchini',
      categoryKey: 'TOPPINGS',
      grams: 45,
      price: 35.0,
      imagePath: 'assets/images/ingredients/addon_zucchini.webp',
    ),
    CustomizationAddOnItem(
      id: 'top-sundried-tomatoes',
      name: 'Sun-Dried Tomatoes',
      categoryKey: 'TOPPINGS',
      grams: 35,
      price: 45.0,
      imagePath: 'assets/images/ingredients/addon_sundried_tomatoes.webp',
    ),
    CustomizationAddOnItem(
      id: 'top-caramelised-onion',
      name: 'Caramelised Onion',
      categoryKey: 'TOPPINGS',
      grams: 40,
      price: 30.0,
      imagePath: 'assets/images/ingredients/addon_caramelised_onion.webp',
    ),
    CustomizationAddOnItem(
      id: 'top-apricots',
      name: 'Dried Apricots',
      categoryKey: 'TOPPINGS',
      grams: 30,
      price: 40.0,
      imagePath: 'assets/images/ingredients/addon_apricots.webp',
    ),
    CustomizationAddOnItem(
      id: 'top-roasted-garlic',
      name: 'Roasted Garlic',
      categoryKey: 'TOPPINGS',
      grams: 25,
      price: 25.0,
      imagePath: 'assets/images/ingredients/addon_roasted_garlic.webp',
    ),

    // 2. Extra Protein
    CustomizationAddOnItem(
      id: 'prot-roasted-chicken',
      name: 'Roasted Chicken',
      categoryKey: 'PROTEIN',
      grams: 80,
      price: 85.0,
      imagePath: 'assets/images/ingredients/addon_roasted_chicken.webp',
      isVeg: false,
    ),
    CustomizationAddOnItem(
      id: 'prot-chicken-salami',
      name: 'Chicken Salami',
      categoryKey: 'PROTEIN',
      grams: 60,
      price: 75.0,
      imagePath: 'assets/images/ingredients/addon_chicken_salami.webp',
      isVeg: false,
    ),
    CustomizationAddOnItem(
      id: 'prot-boiled-egg',
      name: 'Boiled Egg',
      categoryKey: 'PROTEIN',
      grams: 50,
      price: 35.0,
      imagePath: 'assets/images/ingredients/addon_boiled_egg.webp',
      isVeg: false,
    ),
    CustomizationAddOnItem(
      id: 'prot-cottage-cheese',
      name: 'Grilled Cottage Cheese',
      categoryKey: 'PROTEIN',
      grams: 70,
      price: 60.0,
      imagePath: 'assets/images/ingredients/addon_cottage_cheese.webp',
      isVeg: true,
    ),

    // 3. Extra Cheese
    CustomizationAddOnItem(
      id: 'chs-cheddar',
      name: 'Cheddar Cheese',
      categoryKey: 'CHEESE',
      grams: 35,
      price: 55.0,
      imagePath: 'assets/images/ingredients/addon_cheddar.webp',
    ),
    CustomizationAddOnItem(
      id: 'chs-parmesan',
      name: 'Parmesan Cheese',
      categoryKey: 'CHEESE',
      grams: 30,
      price: 65.0,
      imagePath: 'assets/images/ingredients/addon_parmesan.webp',
    ),
    CustomizationAddOnItem(
      id: 'chs-grilled-cottage',
      name: 'Grilled Cottage Cheese',
      categoryKey: 'CHEESE',
      grams: 60,
      price: 60.0,
      imagePath: 'assets/images/ingredients/addon_cottage_cheese.webp',
    ),

    // 4. Extra Fruits & Nuts
    CustomizationAddOnItem(
      id: 'frt-avocado',
      name: 'Hass Avocado',
      categoryKey: 'FRUITS_NUTS',
      grams: 50,
      price: 70.0,
      imagePath: 'assets/images/ingredients/addon_avocado.webp',
    ),
    CustomizationAddOnItem(
      id: 'frt-orange',
      name: 'Egyptian Orange',
      categoryKey: 'FRUITS_NUTS',
      grams: 60,
      price: 45.0,
      imagePath: 'assets/images/ingredients/addon_orange.webp',
    ),
    CustomizationAddOnItem(
      id: 'frt-apple',
      name: 'Washington Apple',
      categoryKey: 'FRUITS_NUTS',
      grams: 50,
      price: 40.0,
      imagePath: 'assets/images/ingredients/addon_apple.webp',
    ),
    CustomizationAddOnItem(
      id: 'frt-grapes',
      name: 'California Grapes',
      categoryKey: 'FRUITS_NUTS',
      grams: 50,
      price: 45.0,
      imagePath: 'assets/images/ingredients/addon_grapes.webp',
    ),
    CustomizationAddOnItem(
      id: 'frt-pineapple',
      name: 'Grilled Pineapple',
      categoryKey: 'FRUITS_NUTS',
      grams: 60,
      price: 40.0,
      imagePath: 'assets/images/ingredients/addon_pineapple.webp',
    ),

    // 5. Extra Dips
    CustomizationAddOnItem(
      id: 'dip-salsa',
      name: 'Salsa',
      categoryKey: 'DIPS',
      grams: 40,
      price: 35.0,
      imagePath: 'assets/images/ingredients/addon_salsa.webp',
    ),
    CustomizationAddOnItem(
      id: 'dip-veg-dip',
      name: 'Organic Vegetable Dip',
      categoryKey: 'DIPS',
      grams: 40,
      price: 40.0,
      imagePath: 'assets/images/ingredients/addon_veg_dip.webp',
    ),
    CustomizationAddOnItem(
      id: 'dip-chimichurri',
      name: 'Chimichurri',
      categoryKey: 'DIPS',
      grams: 35,
      price: 45.0,
      imagePath: 'assets/images/ingredients/addon_chimichurri.webp',
    ),
    CustomizationAddOnItem(
      id: 'dip-yogurt-dip',
      name: 'Yogurt Dip',
      categoryKey: 'DIPS',
      grams: 40,
      price: 35.0,
      imagePath: 'assets/images/ingredients/addon_yogurt_dip.webp',
    ),
    CustomizationAddOnItem(
      id: 'dip-jalapeno',
      name: 'Spicy Jalapeño Dip',
      categoryKey: 'DIPS',
      grams: 35,
      price: 40.0,
      imagePath: 'assets/images/ingredients/addon_jalapeno_dip.webp',
    ),
    CustomizationAddOnItem(
      id: 'dip-lemon-honey',
      name: 'Lemon & Honey Dressing',
      categoryKey: 'DIPS',
      grams: 40,
      price: 35.0,
      imagePath: 'assets/images/ingredients/addon_lemon_honey.webp',
    ),
  ];

  void _ensureDefaults(CatalogProduct p) {
    if (_initializedProductId == p.id) return;
    _initializedProductId = p.id;
    _addOnCounts.clear();
    _quantity = 1;
    _activeToppingCategory = 'ALL';
    if (p.isNaturalProduct && p.effectivePackSizes.isNotEmpty) {
      _selectedPackSize = p.defaultPackSizeOption;
    } else {
      _selectedPackSize = null;
    }
  }

  List<CustomizationAddOnItem> get _effectiveAddOns => _allAddOns;

  List<CustomizationAddOnItem> _availableAddOnsFor(CatalogProduct product) {
    final recipeAddOns = product.ingredientBreakdown
        .where((ing) =>
            (ing.grams > 0 || ing.extraPrice > 0) &&
            (ing.groupKey.isNotEmpty || ing.extraPrice > 0))
        .map((ing) {
      final matched = _effectiveAddOns
          .where((a) => a.name.toLowerCase() == ing.name.toLowerCase())
          .firstOrNull;
      return CustomizationAddOnItem(
        id: ing.id.isNotEmpty
            ? ing.id
            : (matched?.id ?? 'recipe-${ing.name.toLowerCase()}'),
        name: ing.name,
        categoryKey: ing.groupKey.isNotEmpty
            ? ing.groupKey
            : (matched?.categoryKey ?? 'TOPPINGS'),
        grams: ing.grams > 0 ? ing.grams : (matched?.grams ?? 50),
        price: ing.extraPrice,
        imagePath: (ing.imagePath != null && ing.imagePath!.isNotEmpty)
            ? ing.imagePath!
            : (matched?.imagePath ?? ''),
      );
    }).toList();
    if (recipeAddOns.isNotEmpty) {
      return recipeAddOns;
    }

    if (product.assignedAddOnIds.isNotEmpty) {
      final assignedSet = product.assignedAddOnIds.toSet();
      return _effectiveAddOns
          .where((addon) => assignedSet.contains(addon.id))
          .toList();
    }
    final existing = <String>{
      ...product.ingredientBreakdown.map((i) => i.name.toLowerCase()),
      ...product.ingredients.map((i) => i.toLowerCase()),
    };
    return _effectiveAddOns.where((addon) {
      final low = addon.name.toLowerCase();
      return !existing.any((e) => e.contains(low) || low.contains(e));
    }).toList();
  }

  double get _addOnsTotal {
    double sum = 0;
    for (final entry in _addOnCounts.entries) {
      if (entry.value <= 0) continue;
      final item = _effectiveAddOns.where((a) => a.id == entry.key).firstOrNull;
      if (item != null) sum += item.price * entry.value;
    }
    return sum;
  }

  int get _selectedAddOnUnits =>
      _addOnCounts.values.fold<int>(0, (s, q) => s + q);

  void _setToppingQty(String id, int nextQty) {
    setState(() {
      if (nextQty <= 0) {
        _addOnCounts.remove(id);
      } else {
        _addOnCounts[id] = nextQty.clamp(1, 3);
      }
    });
  }

  void _addToCart(BuildContext context, CatalogProduct p) {
    final store = WebsiteAppStore.instance;
    if (p.isNaturalProduct && _selectedPackSize != null) {
      final pack = _selectedPackSize!;
      final adjusted = p.copyWith(
        id: '${p.id}-${pack.id}',
        price: pack.price,
        portion: pack.label,
        totalWeightGrams: pack.normalizedAmount,
      );
      store.addProductToCart(adjusted, _quantity);
    } else {
      final extras = _addOnCounts.entries.where((e) => e.value > 0).toList();
      if (extras.isEmpty) {
        store.addProductToCart(p, _quantity);
      } else {
        final addOnLabels = <String>[];
        double extraPrice = 0;
        for (final entry in extras) {
          final item = _effectiveAddOns.firstWhere((a) => a.id == entry.key);
          addOnLabels.add(
              entry.value > 1 ? '${entry.value}× ${item.name}' : item.name);
          extraPrice += item.price * entry.value;
        }
        store.addCustomCartItem(
          CartItem(
            id: '${p.id}-custom-${addOnLabels.join(',').hashCode}',
            name: p.name,
            price: p.price + extraPrice,
            quantity: _quantity,
            image: p.imagePath,
            tag: p.tag,
            subtitle:
                '${p.calories} kcal • ${p.portion} (+${addOnLabels.join(', ')})',
            customizedAddOns: addOnLabels,
            basePrice: p.price,
            extraPrice: extraPrice,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final product =
            widget.initialProduct ?? store.findProductBySlugOrId(widget.slug);
        if (product == null) {
          return WebsitePageShell(
            breadcrumbs: const [WebsiteBreadcrumbItem(label: 'Product Details')],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 96, horizontal: 24),
              child: Center(
                child: store.isLoadingCatalog
                    ? const CircularProgressIndicator(
                        color: AppColors.brandPurple)
                    : Column(
                        children: [
                          const Icon(Icons.search_off_rounded,
                              size: 56, color: AppColors.brandPurple),
                          const SizedBox(height: 16),
                          const Text(
                            'Product Not Found',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: () => Navigator.of(ctx)
                                .pushReplacementNamed('/salads'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.coral,
                              foregroundColor: AppColors.pureWhite,
                            ),
                            child: const Text('Explore Our Menu'),
                          ),
                        ],
                      ),
              ),
            ),
          );
        }

        _ensureDefaults(product);
        final categoryRoute = store.categoryRouteForProduct(product);
        final categoryLabel = store.categoryLabelForRoute(categoryRoute);
        final isSaved = store.isProductSaved(product);

        final unitPrice = product.isNaturalProduct && _selectedPackSize != null
            ? _selectedPackSize!.price
            : (product.price + _addOnsTotal);
        final totalPrice = unitPrice * _quantity;
        final isAvailable = product.isNaturalProduct && _selectedPackSize != null
            ? _selectedPackSize!.isAvailable
            : true;

        final width = MediaQuery.sizeOf(ctx).width;
        final isDesktop = width >= 980;
        final horizontalPad = isDesktop ? 64.0 : (width >= 640 ? 32.0 : 20.0);
        final addOns =
            product.isCustomizable ? _availableAddOnsFor(product) : const <CustomizationAddOnItem>[];

        final relatedProducts = store.products
            .where((other) =>
                other.id != product.id &&
                other.isNaturalProduct == product.isNaturalProduct)
            .take(4)
            .toList();

        return WebsitePageShell(
          breadcrumbs: [
            WebsiteBreadcrumbItem(label: categoryLabel, route: categoryRoute),
            WebsiteBreadcrumbItem(label: product.name),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Two-Column Product Showcase
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: isDesktop ? 44 : 28,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1240),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () =>
                              Navigator.of(ctx).pushNamed(categoryRoute),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.arrow_back_rounded,
                                    size: 18, color: AppColors.brandPurple),
                                const SizedBox(width: 6),
                                Text(
                                  'Back to $categoryLabel',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.brandPurple,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (isDesktop)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: _buildGalleryLeftColumn(
                                    ctx, product, isSaved, store),
                              ),
                              const SizedBox(width: 52),
                              Expanded(
                                flex: 6,
                                child: _buildInfoRightColumn(
                                  ctx,
                                  product,
                                  unitPrice,
                                  totalPrice,
                                  isAvailable,
                                  categoryLabel,
                                ),
                              ),
                            ],
                          )
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildGalleryLeftColumn(
                                  ctx, product, isSaved, store),
                              const SizedBox(height: 28),
                              _buildInfoRightColumn(
                                ctx,
                                product,
                                unitPrice,
                                totalPrice,
                                isAvailable,
                                categoryLabel,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // 2. Full Image-Led Add Toppings & Dressings Section (Fresh Salads / Bowls)
              if (product.isCustomizable && addOns.isNotEmpty)
                _buildAddToppingsShowcase(
                  ctx,
                  product,
                  addOns,
                  unitPrice,
                  totalPrice,
                  horizontalPad,
                  width,
                ),

              // 3. You May Also Like
              if (relatedProducts.isNotEmpty)
                _buildRelatedSection(ctx, relatedProducts, horizontalPad, width),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGalleryLeftColumn(
    BuildContext context,
    CatalogProduct product,
    bool isSaved,
    WebsiteAppStore store,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFBF9FE),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: 1.05,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SaladovaImage.asset(
              product.imagePath,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
            Positioned(
              top: 16,
              left: 16,
              child: SaladovaNutritionBadge(text: product.tag),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: Material(
                color: AppColors.pureWhite.withValues(alpha: 0.94),
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: () async {
                    if (!store.isAuthenticated) {
                      Navigator.of(context).pushNamed(
                          '/login?redirect=${Uri.encodeComponent('/products/${widget.slug}')}');
                      return;
                    }
                    await store.toggleSavedProduct(product);
                  },
                  customBorder: const CircleBorder(),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Icon(
                      isSaved
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 22,
                      color:
                          isSaved ? AppColors.coral : AppColors.darkCharcoal,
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

  Widget _buildInfoRightColumn(
    BuildContext context,
    CatalogProduct product,
    double unitPrice,
    double totalPrice,
    bool isAvailable,
    String categoryLabel,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              product.isNaturalProduct
                  ? product.effectiveBrand.toUpperCase()
                  : categoryLabel.toUpperCase(),
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.8,
                color: AppColors.brandPurple,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isAvailable
                    ? const Color(0xFF0F8A43).withValues(alpha: 0.10)
                    : AppColors.error.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isAvailable
                    ? (product.isNaturalProduct ? 'IN STOCK' : 'FRESH TO ORDER')
                    : 'UNAVAILABLE',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color:
                      isAvailable ? const Color(0xFF0F8A43) : AppColors.error,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          product.name,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 1.12,
            letterSpacing: -0.7,
            color: AppColors.darkCharcoal,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '₹${unitPrice.toStringAsFixed(0)}',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: AppColors.brandPurple,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              product.isNaturalProduct
                  ? (_selectedPackSize?.label ?? product.defaultPackSizeLabel)
                  : product.portion,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
            if (!product.isNaturalProduct && _addOnsTotal > 0) ...[
              const SizedBox(width: 10),
              Text(
                '(Includes +₹${_addOnsTotal.toStringAsFixed(0)} toppings)',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.coralDark,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        Text(
          product.description.isNotEmpty
              ? product.description
              : product.effectiveShortDescription,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15.5,
            height: 1.6,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 24),

        if (product.isNaturalProduct) ...[
          const Text(
            'Select Pack Size',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: product.effectivePackSizes.map((opt) {
              final selected = opt.isAvailable &&
                  _selectedPackSize != null &&
                  _selectedPackSize!.id == opt.id;
              return InkWell(
                onTap: opt.isAvailable
                    ? () => setState(() => _selectedPackSize = opt)
                    : null,
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  constraints: const BoxConstraints(minWidth: 112),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: !opt.isAvailable
                        ? const Color(0xFFF5F4F8)
                        : (selected
                            ? const Color(0xFFF3EBFF)
                            : const Color(0xFFFAFAFC)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: !opt.isAvailable
                          ? const Color(0xFFE7E4EE)
                          : (selected
                              ? AppColors.brandPurple
                              : const Color(0xFFE2DFEC)),
                      width: selected ? 1.8 : 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selected) ...[
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: AppColors.brandPurple,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            opt.label,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13.5,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                              color: !opt.isAvailable
                                  ? const Color(0xFFA29CB2)
                                  : (selected
                                      ? AppColors.brandPurple
                                      : AppColors.darkCharcoal),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        opt.isAvailable
                            ? '₹${opt.price.toStringAsFixed(0)}'
                            : 'Out of stock',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: !opt.isAvailable
                              ? const Color(0xFFA29CB2)
                              : (selected
                                  ? const Color(0xFF3E0059)
                                  : AppColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Wrap(
              spacing: 28,
              runSpacing: 12,
              children: [
                _DetailMacroStat(
                    label: 'Calories', value: '${product.calories} kcal'),
                _DetailMacroStat(
                    label: 'Protein',
                    value: '${product.protein.toStringAsFixed(1)} g'),
                _DetailMacroStat(
                    label: 'Carbs',
                    value: '${product.carbs.toStringAsFixed(1)} g'),
                _DetailMacroStat(
                    label: 'Fats',
                    value: '${product.fats.toStringAsFixed(1)} g'),
                _DetailMacroStat(
                    label: 'Fibre',
                    value: '${product.fibre.toStringAsFixed(1)} g'),
                _DetailMacroStat(
                    label: 'Serving', value: '${product.totalWeightGrams} g'),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (product.ingredientBreakdown.any((ing) => ing.grams > 0)) ...[
            const Text(
              'What Is Inside This Bowl',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: product.ingredientBreakdown
                  .where((ing) => ing.grams > 0)
                  .map((ing) {
                return Container(
                  padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipOval(
                        child: SaladovaImage(
                          path: ing.displayImagePath,
                          width: 28,
                          height: 28,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${ing.name} (${ing.grams}g)',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
          ],
        ],

        // Quantity Stepper + Add to Cart CTA
        Row(
          children: [
            Container(
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderSubtle, width: 1.3),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_rounded, size: 20),
                    onPressed: _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '$_quantity',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_rounded, size: 20),
                    onPressed: () => setState(() => _quantity++),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed:
                      isAvailable ? () => _addToCart(context, product) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.coral,
                    foregroundColor: AppColors.pureWhite,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Add to Cart • ₹${totalPrice.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        if (product.isNaturalProduct &&
            product.effectiveNaturalSections.isNotEmpty) ...[
          const SizedBox(height: 32),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 18),
          for (final sec in product.effectiveNaturalSections)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF9FC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sec.heading,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandPurple,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (sec.bodyText != null && sec.bodyText!.isNotEmpty)
                      Text(
                        sec.bodyText!,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13.5,
                          height: 1.55,
                          color: AppColors.textMuted,
                        ),
                      ),
                    for (final item in sec.items)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• $item',
                            style: const TextStyle(
                                fontFamily: 'Poppins', fontSize: 13.5)),
                      ),
                    for (final item in sec.storageInstructions)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• Storage: $item',
                            style: const TextStyle(
                                fontFamily: 'Poppins', fontSize: 13.5)),
                      ),
                    for (final item in sec.usageInstructions)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• Usage: $item',
                            style: const TextStyle(
                                fontFamily: 'Poppins', fontSize: 13.5)),
                      ),
                    for (final b in sec.benefits)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('✓ ${b.text}',
                            style: const TextStyle(
                                fontFamily: 'Poppins', fontSize: 13.5)),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildAddToppingsShowcase(
    BuildContext context,
    CatalogProduct product,
    List<CustomizationAddOnItem> availableAddOns,
    double unitPrice,
    double totalPrice,
    double horizontalPad,
    double width,
  ) {
    final displayedAddOns = _activeToppingCategory == 'ALL'
        ? availableAddOns
        : availableAddOns.where((a) {
            final sub = _subCategoryByAddOnId[a.id] ?? a.websiteSubCategory;
            return sub == _activeToppingCategory;
          }).toList();

    final categoryColumns = width >= 1024 ? 5 : (width >= 680 ? 3 : 2);
    final categoryRows = <List<_ToppingCategoryMeta>>[];
    for (var i = 0; i < _toppingCategories.length; i += categoryColumns) {
      categoryRows.add(_toppingCategories.sublist(
          i, math.min(i + categoryColumns, _toppingCategories.length)));
    }

    final columns = width >= 1160
        ? 4
        : (width >= 820 ? 3 : (width >= 540 ? 2 : 1));
    final rows = <List<CustomizationAddOnItem>>[];
    for (var i = 0; i < displayedAddOns.length; i += columns) {
      rows.add(displayedAddOns.sublist(
          i, math.min(i + columns, displayedAddOns.length)));
    }

    final selectedAddOns = availableAddOns
        .where((a) => (_addOnCounts[a.id] ?? 0) > 0)
        .toList();

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFAF9FC),
        border: Border(
          top: BorderSide(color: AppColors.borderSubtle),
          bottom: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: 52,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CUSTOMIZE YOUR BOWL',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.0,
                  color: AppColors.coralDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Add Extra Toppings, Proteins & Dressings',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: AppColors.brandPurple,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Browse 10 culinary ingredient categories with portion weights and instant pricing updates.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14.5,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () => setState(() => _activeToppingCategory = 'ALL'),
                borderRadius: BorderRadius.circular(24),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: _activeToppingCategory == 'ALL'
                        ? AppColors.brandPurple
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _activeToppingCategory == 'ALL'
                          ? AppColors.brandPurple
                          : AppColors.borderSubtle,
                      width: 1.4,
                    ),
                  ),
                  child: Text(
                    'All Categories (${availableAddOns.length})',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _activeToppingCategory == 'ALL'
                          ? AppColors.pureWhite
                          : AppColors.brandPurple,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Multi-Row Ingredient Category Grid (5 per row on desktop, all visible together)
              Column(
                children: [
                  for (var r = 0; r < categoryRows.length; r++) ...[
                    if (r > 0) const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var c = 0; c < categoryColumns; c++) ...[
                            if (c > 0) const SizedBox(width: 12),
                            if (c < categoryRows[r].length)
                              Expanded(
                                child: _buildCategoryTile(
                                  categoryRows[r][c],
                                  availableAddOns,
                                ),
                              )
                            else
                              const Expanded(child: SizedBox.shrink()),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 28),

              // Image-Led Topping Cards Grid
              for (var r = 0; r < rows.length; r++) ...[
                if (r > 0) const SizedBox(height: 20),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var c = 0; c < columns; c++) ...[
                        if (c > 0) const SizedBox(width: 20),
                        if (c < rows[r].length)
                          Expanded(
                            child: _ToppingPhotoCard(
                              addon: rows[r][c],
                              quantity: _addOnCounts[rows[r][c].id] ?? 0,
                              onChanged: (q) =>
                                  _setToppingQty(rows[r][c].id, q),
                            ),
                          )
                        else
                          const Expanded(child: SizedBox.shrink()),
                      ],
                    ],
                  ),
                ),
              ],

              // Live Selected Toppings & Purchase Strip
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.selectedBorder),
                  boxShadow: AppShadows.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (selectedAddOns.isNotEmpty) ...[
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: selectedAddOns.map((a) {
                          final q = _addOnCounts[a.id] ?? 1;
                          return Chip(
                            avatar: ClipOval(
                              child: SaladovaImage.asset(a.imagePath,
                                  fit: BoxFit.cover),
                            ),
                            label: Text(
                              '${q > 1 ? '$q× ' : ''}${a.name} (+₹${(a.price * q).toStringAsFixed(0)})',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onDeleted: () => _setToppingQty(a.id, 0),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Wrap(
                      spacing: 24,
                      runSpacing: 14,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedAddOnUnits == 0
                                  ? 'No extra toppings selected (Base bowl price applies)'
                                  : '$_selectedAddOnUnits extra topping(s) selected (+₹${_addOnsTotal.toStringAsFixed(0)})',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Updated Total ($_quantity × ₹${unitPrice.toStringAsFixed(0)}): ₹${totalPrice.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.brandPurple,
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton(
                          onPressed: () => _addToCart(context, product),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.coral,
                            foregroundColor: AppColors.pureWhite,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 30, vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            'Add Customized Salad • ₹${totalPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRelatedSection(
    BuildContext context,
    List<CatalogProduct> related,
    double horizontalPad,
    double width,
  ) {
    final columns = width >= 1100 ? 4 : (width >= 680 ? 2 : 1);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'You May Also Enjoy',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 20),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0;
                        i < math.min(columns, related.length);
                        i++) ...[
                      if (i > 0) const SizedBox(width: 22),
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.of(context).pushReplacementNamed(
                              '/products/${WebsiteAppStore.productSlugFor(related[i])}'),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                  aspectRatio: 4 / 3,
                                  child: SaladovaImage.asset(
                                      related[i].imagePath,
                                      fit: BoxFit.cover),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        related[i].name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '₹${related[i].price.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.brandPurple,
                                        ),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryTile(
    _ToppingCategoryMeta meta,
    List<CustomizationAddOnItem> availableAddOns,
  ) {
    final matching = availableAddOns
        .where((a) => _subCategoryByAddOnId[a.id] == meta.key)
        .toList();
    final addedQty = matching.fold<int>(
      0,
      (sum, item) => sum + (_addOnCounts[item.id] ?? 0),
    );
    final selected = _activeToppingCategory == meta.key;

    return InkWell(
      onTap: matching.isNotEmpty
          ? () => setState(() => _activeToppingCategory = meta.key)
          : null,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandPurple : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AppColors.brandPurple
                : (addedQty > 0
                    ? AppColors.coral.withValues(alpha: 0.7)
                    : AppColors.borderSubtle),
            width: selected ? 1.8 : 1.1,
          ),
          boxShadow: selected ? AppShadows.sm : null,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? AppColors.electricLime
                      : AppColors.borderSubtle,
                  width: selected ? 1.5 : 1.0,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: SaladovaImage.asset(
                meta.thumbImage,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    meta.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? AppColors.pureWhite
                          : AppColors.darkCharcoal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    addedQty > 0
                        ? '${matching.length} options • $addedQty added'
                        : '${matching.length} options',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: addedQty > 0
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selected
                          ? (addedQty > 0
                              ? AppColors.electricLime
                              : AppColors.pureWhite.withValues(alpha: 0.84))
                          : (addedQty > 0
                              ? AppColors.coralDark
                              : AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToppingPhotoCard extends StatefulWidget {
  final CustomizationAddOnItem addon;
  final int quantity;
  final ValueChanged<int> onChanged;

  const _ToppingPhotoCard({
    required this.addon,
    required this.quantity,
    required this.onChanged,
  });

  @override
  State<_ToppingPhotoCard> createState() => _ToppingPhotoCardState();
}

class _ToppingPhotoCardState extends State<_ToppingPhotoCard> {
  bool _hovered = false;

  String _subtitleFor(CustomizationAddOnItem a) {
    switch (a.categoryKey) {
      case 'PROTEIN':
        return '${a.grams}g freshly prepared protein portion';
      case 'CHEESE':
        return '${a.grams}g artisan cheese garnish';
      case 'FRUITS_NUTS':
        return '${a.grams}g ripe fruits & crunch';
      case 'DIPS':
        return '${a.grams}g house-crafted side dressing';
      default:
        return '${a.grams}g fresh farm topping';
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.addon;
    final selected = widget.quantity > 0;
    final disableMotion = MediaQuery.disableAnimationsOf(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => widget.onChanged(selected ? 0 : 1),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFAF6FF) : AppColors.pureWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppColors.brandPurple
                  : (_hovered ? AppColors.selectedBorder : AppColors.borderSubtle),
              width: selected ? 1.8 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _hovered ? 0.08 : 0.03),
                blurRadius: _hovered ? 18 : 8,
                offset: Offset(0, _hovered ? 6 : 2),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Container(
                  color: const Color(0xFFFBF9FE),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedScale(
                        scale: (disableMotion || !_hovered) ? 1.0 : 1.05,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: SaladovaImage.asset(a.imagePath,
                            fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: a.isVeg
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFFDC2626),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '+ ₹${a.price.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandPurple,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (selected)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.brandPurple,
                            ),
                            child: const Icon(Icons.check_rounded,
                                size: 16, color: AppColors.pureWhite),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _subtitleFor(a),
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 12),
                      if (!selected)
                        SizedBox(
                          width: double.infinity,
                          height: 36,
                          child: OutlinedButton.icon(
                            onPressed: () => widget.onChanged(1),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.coral,
                              side: const BorderSide(color: AppColors.coral),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: Text(
                              'Add (+₹${a.price.toStringAsFixed(0)})',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                      else
                        Container(
                          width: double.infinity,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.brandPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_rounded,
                                    size: 16, color: AppColors.pureWhite),
                                onPressed: () =>
                                    widget.onChanged(widget.quantity - 1),
                                padding: EdgeInsets.zero,
                              ),
                              Text(
                                '${widget.quantity} Added',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.pureWhite,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_rounded,
                                    size: 16, color: AppColors.pureWhite),
                                onPressed: () =>
                                    widget.onChanged(widget.quantity + 1),
                                padding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailMacroStat extends StatelessWidget {
  final String label;
  final String value;

  const _DetailMacroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.darkCharcoal,
          ),
        ),
      ],
    );
  }
}
