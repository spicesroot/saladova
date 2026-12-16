import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/catalog_item.dart';
import '../models/cart_item.dart';
import '../widgets/hot_picks_product_card.dart';
import '../widgets/natural_product_card.dart';
import '../widgets/saladova_floating_cart_bar.dart';
import 'product_detail_sheet.dart';
import 'product_customization_sheet.dart';

/// Single unified Order Listing screen for all SALADOVA Fresh Food categories:
/// - Salads
/// - Beverages
/// - Sandwiches
///
/// Features:
/// 1. Category selector pills allowing instant category switching in-place without page push.
/// 2. Interactive BYOS Studio launch card.
/// 3. Search, Diet filters (All, Veg, Non-Veg), and sorting.
/// 4. Reuses [HotPicksProductCard] in [ProductCardLayout.listRow] mode.
/// 5. Operates in standalone mode (with back button) or embedded mode (in bottom navigation Order tab).
class SaladsCategoryScreen extends StatefulWidget {
  final List<CatalogProduct> products;
  final List<CatalogCategory> categories;
  final List<CartItem> cartItems;
  final Function(CatalogProduct, int) onAddToCart;
  final Function(CartItem)? onRemoveCartItem;
  final VoidCallback onOpenCart;
  final String initialDietFilter; // 'ALL', 'VEG', 'NON_VEG'
  final String? categoryCode; // 'SALADS', 'BEVERAGES', 'SANDWICHES', 'VINEGAR', etc.
  final String? initialCategory; // Alias for categoryCode, defaults to 'SALADS'
  final String? categoryTitle;
  final bool isEmbedded; // If true, embedded in bottom navigation tab (no back button)
  final VoidCallback? onOpenByosStepper;
  final ValueChanged<String>? onCategoryChanged;
  final ValueChanged<String>? onDietFilterChanged;
  final PreferredSizeWidget Function(BuildContext)? sharedHeaderBuilder;
  final Set<String> savedProductIds;
  final Future<void> Function(CatalogProduct)? onToggleSavedProduct;

  const SaladsCategoryScreen({
    super.key,
    required this.products,
    this.categories = const <CatalogCategory>[],
    required this.cartItems,
    required this.onAddToCart,
    this.onRemoveCartItem,
    required this.onOpenCart,
    this.initialDietFilter = 'ALL',
    this.categoryCode,
    this.initialCategory,
    this.categoryTitle,
    this.isEmbedded = false,
    this.onOpenByosStepper,
    this.onCategoryChanged,
    this.onDietFilterChanged,
    this.sharedHeaderBuilder,
    this.savedProductIds = const <String>{},
    this.onToggleSavedProduct,
  });

  @override
  State<SaladsCategoryScreen> createState() => _SaladsCategoryScreenState();
}

class _SaladsCategoryScreenState extends State<SaladsCategoryScreen> {
  late String _selectedCategory;
  late String _dietFilter;
  final Set<String> _selectedMoreFilters = <String>{};
  String _sortOption = 'RELEVANCE';

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory ?? widget.categoryCode ?? 'SALADS';
    _dietFilter = widget.initialDietFilter;
    _sortOption = 'RELEVANCE';
  }

  @override
  void didUpdateWidget(SaladsCategoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextCategory = widget.initialCategory != oldWidget.initialCategory
        ? widget.initialCategory
        : (widget.categoryCode != oldWidget.categoryCode ? widget.categoryCode : null);
    if (nextCategory != null) {
      setState(() {
        _selectedCategory = nextCategory;
      });
    }
    if (widget.initialDietFilter != oldWidget.initialDietFilter) {
      setState(() {
        _dietFilter = widget.initialDietFilter;
      });
    }
  }

  bool _isProductSaved(CatalogProduct product) {
    return widget.savedProductIds.contains(product.id) ||
        widget.savedProductIds.contains(product.name);
  }

  void _openProductDetail(CatalogProduct product) {
    if (product.isCustomizable) {
      showProductCustomizationSheet(context, product, widget.onAddToCart);
    } else {
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (_) => ProductDetailSheet(
          product: product,
          onAddToCart: widget.onAddToCart,
          isSaved: _isProductSaved(product),
          onToggleSave: widget.onToggleSavedProduct != null
              ? () => widget.onToggleSavedProduct!(product)
              : null,
        ),
      );
    }
  }

  String _getCategoryDisplayName(String code) {
    switch (code.toUpperCase()) {
      case 'SALADS':
      case 'READY_SALADS':
        return 'GOURMET SALADS';
      case 'BEVERAGES':
        return 'COLD-PRESSED BEVERAGES';
      case 'SANDWICHES':
        return 'ARTISANAL SANDWICHES';
      case 'VINEGAR':
        return 'NATURAL LIVING VINEGARS';
      case 'SPICES':
        return 'NATURAL ARTISANAL SPICES';
      case 'SAUCE':
        return 'NATURAL ARTISANAL SAUCES';
      case 'OIL':
        return 'COLD-PRESSED NATURAL OILS';
      default:
        return code.toUpperCase();
    }
  }

  bool get _isNaturalCategory {
    final upper = _selectedCategory.toUpperCase();
    if (const {
      'VINEGAR',
      'SPICES',
      'SAUCE',
      'OIL',
      'SPICES_ROOTS',
    }.contains(upper)) {
      return true;
    }
    return widget.categories.any(
      (c) =>
          c.code.trim().toUpperCase() == upper &&
          c.division == 'NATURAL_PRODUCTS',
    );
  }

  List<CatalogProduct> _getCategoryProducts(String categoryCode) {
    final code = categoryCode.toUpperCase();
    return widget.products.where((p) {
      if (code == 'VINEGAR') {
        return p.category == 'VINEGAR' || p.naturalCategory == 'VINEGARS' || p.name.toUpperCase().contains('VINEGAR');
      } else if (code == 'SPICES') {
        return p.category == 'SPICES' || p.naturalCategory == 'SPICES' || p.name.toUpperCase().contains('SPICE') || p.name.toUpperCase().contains('SUGAR');
      } else if (code == 'SAUCE') {
        return p.category == 'SAUCE' || p.naturalCategory == 'SAUCES' || p.naturalCategory == 'SAUCE' || p.name.toUpperCase().contains('SAUCE');
      } else if (code == 'OIL') {
        return p.category == 'OIL' || p.naturalCategory == 'OILS' || p.name.toUpperCase().contains('OIL');
      } else if (code == 'BEVERAGES') {
        return p.category == 'BEVERAGES' || p.name.toLowerCase().contains('elixir') || p.name.toLowerCase().contains('tonic');
      } else if (code == 'SANDWICHES') {
        return p.category == 'SANDWICHES' || p.name.toLowerCase().contains('sandwich') || p.name.toLowerCase().contains('panini') || p.name.toLowerCase().contains('club');
      } else if (code == 'SALADS') {
        final isSalad = p.category == 'SALADS' ||
            p.category == 'READY_SALADS' ||
            p.category == 'HEALTHY_BOWLS' ||
            p.category == 'CHEF_MEALS';
        return isSalad;
      } else {
        return p.category.toUpperCase() == code;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isNaturalListing = _isNaturalCategory;

    // 1. Filter products for active category
    final allCategoryProducts = _getCategoryProducts(_selectedCategory);

    // 2. Apply active Fresh Food filters only for Fresh Food categories
    var displayed = isNaturalListing
        ? List<CatalogProduct>.from(allCategoryProducts)
        : allCategoryProducts.where((p) {
      // A. Dietary Type filter
      if (_dietFilter == 'VEG' && !p.isVeg) return false;
      if (_dietFilter == 'NON_VEG' && p.isVeg) return false;

      // B. More Filters (Multi-select: all selected filters must match)
      for (final filter in _selectedMoreFilters) {
        switch (filter) {
          case 'BESTSELLER':
            final isBestseller = p.isFeatured ||
                p.tag.toLowerCase().contains('bestseller') ||
                p.tag.toLowerCase().contains('high protein') ||
                p.tag.toLowerCase().contains('signature');
            if (!isBestseller) return false;
            break;

          case 'VEGAN':
            final isVegan = p.allergens.any((a) => a.toLowerCase().contains('vegan')) ||
                p.tag.toLowerCase().contains('vegan') ||
                p.description.toLowerCase().contains('vegan');
            if (!isVegan) return false;
            break;

          case 'GLUTEN_FREE':
            final isGlutenFree = p.allergens.any((a) => a.toLowerCase().contains('gluten-free')) ||
                (!p.allergens.any((a) => a.toLowerCase().contains('contains wheat') || a.toLowerCase().contains('contains gluten')) &&
                 !p.ingredients.any((i) => i.toLowerCase().contains('sourdough') || i.toLowerCase().contains('panini') || i.toLowerCase().contains('wheat')));
            if (!isGlutenFree) return false;
            break;

          case 'LACTOSE_FREE':
            final isLactoseFree = p.allergens.any((a) => a.toLowerCase().contains('dairy-free') || a.toLowerCase().contains('lactose-free') || a.toLowerCase().contains('vegan')) ||
                (!p.allergens.any((a) => a.toLowerCase().contains('contains dairy') || a.toLowerCase().contains('contains milk')) &&
                 !p.ingredients.any((i) => i.toLowerCase().contains('paneer') || i.toLowerCase().contains('cheese') || i.toLowerCase().contains('mozzarella')));
            if (!isLactoseFree) return false;
            break;

          case 'NO_ONION_GARLIC':
            final hasOnionGarlic = p.ingredients.any((i) =>
                i.toLowerCase().contains('onion') ||
                i.toLowerCase().contains('garlic') ||
                i.toLowerCase().contains('shallot')) ||
                p.description.toLowerCase().contains('shallot') ||
                p.description.toLowerCase().contains('garlic') ||
                p.description.toLowerCase().contains('onion');
            if (hasOnionGarlic) return false;
            break;
        }
      }
      return true;
    }).toList();

    // 3. Apply sorting
    switch (_sortOption) {
      case 'PROTEIN_HIGH':
        displayed.sort((a, b) => b.protein.compareTo(a.protein));
        break;
      case 'CALORIES_LOW':
        displayed.sort((a, b) => a.calories.compareTo(b.calories));
        break;
      case 'CARBS_LOW':
        displayed.sort((a, b) => a.carbs.compareTo(b.carbs));
        break;
      case 'FIBRE_HIGH':
        displayed.sort((a, b) => b.fibre.compareTo(a.fibre));
        break;
      case 'FAT_LOW':
        displayed.sort((a, b) => a.fats.compareTo(b.fats));
        break;
      case 'PRICE_LOW':
        displayed.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'PRICE_HIGH':
        displayed.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'RELEVANCE':
      default:
        break;
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;

    // Category counts for quick switching pills
    final saladsCount = _getCategoryProducts('SALADS').length;
    final beveragesCount = _getCategoryProducts('BEVERAGES').length;
    final sandwichesCount = _getCategoryProducts('SANDWICHES').length;

    final vinegarCount = _getCategoryProducts('VINEGAR').length;
    final spicesCount = _getCategoryProducts('SPICES').length;
    final sauceCount = _getCategoryProducts('SAUCE').length;
    final oilCount = _getCategoryProducts('OIL').length;

    return Scaffold(
      backgroundColor: AppColors.pureWhite, // PURE WHITE CANVAS
      extendBody: !widget.isEmbedded,
      appBar: widget.isEmbedded ? null : widget.sharedHeaderBuilder?.call(context),
      bottomNavigationBar: (!widget.isEmbedded && widget.cartItems.isNotEmpty)
          ? _buildStandaloneFloatingCartBar(context)
          : null,
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 64 : AppSpacing.space4,
          vertical: AppSpacing.space3,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isNaturalListing) ...[
              // Clean Back Navigation Row without duplicate header logos/bag/location
              Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F7FA),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE5E0EE), width: 0.8),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 18,
                        color: Color(0xFF272139),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _getCategoryDisplayName(_selectedCategory),
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: Color(0xFF272139),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // NATURAL PRODUCTS CATEGORY NAVIGATION
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    _categoryTabPill(
                      code: 'VINEGAR',
                      label: 'Natural Vinegar',
                      count: vinegarCount,
                      icon: Icons.science_outlined,
                    ),
                    const SizedBox(width: 6),
                    _categoryTabPill(
                      code: 'SPICES',
                      label: 'Natural Spices',
                      count: spicesCount,
                      icon: Icons.spa_outlined,
                    ),
                    const SizedBox(width: 6),
                    _categoryTabPill(
                      code: 'SAUCE',
                      label: 'Natural Sauce',
                      count: sauceCount,
                      icon: Icons.water_drop_outlined,
                    ),
                    const SizedBox(width: 6),
                    _categoryTabPill(
                      code: 'OIL',
                      label: 'Natural Oil',
                      count: oilCount,
                      icon: Icons.opacity_outlined,
                    ),
                    ...widget.categories
                        .where((c) =>
                            c.division == 'NATURAL_PRODUCTS' &&
                            !const {'VINEGAR', 'SPICES', 'SAUCE', 'OIL'}
                                .contains(c.code.toUpperCase()))
                        .map((c) => Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: _categoryTabPill(
                                code: c.code.toUpperCase(),
                                label: c.name,
                                count: _getCategoryProducts(c.code).length,
                                icon: Icons.kitchen_outlined,
                              ),
                            )),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ] else ...[
              // -------------------------------------------------------------
              // 1. UNIFIED FRESH FOOD CATEGORY SWITCHER (In-place instant toggle)
              // -------------------------------------------------------------
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    _categoryTabPill(
                      code: 'SALADS',
                      label: 'Salads',
                      count: saladsCount,
                      icon: Icons.eco_outlined,
                    ),
                    const SizedBox(width: 6),
                    _categoryTabPill(
                      code: 'BEVERAGES',
                      label: 'Beverages',
                      count: beveragesCount,
                      icon: Icons.local_drink_outlined,
                    ),
                    const SizedBox(width: 6),
                    _categoryTabPill(
                      code: 'SANDWICHES',
                      label: 'Sandwiches',
                      count: sandwichesCount,
                      icon: Icons.lunch_dining_outlined,
                    ),
                    ...widget.categories
                        .where((c) =>
                            c.division == 'FRESH_FOOD' &&
                            !const {'SALADS', 'BEVERAGES', 'SANDWICHES'}
                                .contains(c.code.toUpperCase()))
                        .map((c) => Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: _categoryTabPill(
                                code: c.code.toUpperCase(),
                                label: c.name,
                                count: _getCategoryProducts(c.code).length,
                                icon: Icons.restaurant_menu_outlined,
                              ),
                            )),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // -------------------------------------------------------------
              // 2. FINAL FILTER TOOLBAR (Exactly THREE compact dropdown pills in one responsive row)
              // -------------------------------------------------------------
              Row(
                children: [
                  Expanded(child: _buildDietaryTypeDropdown()),
                  const SizedBox(width: 6),
                  Expanded(child: _buildMoreFiltersDropdown()),
                  const SizedBox(width: 6),
                  Expanded(child: _buildSortByDropdown()),
                ],
              ),

              const SizedBox(height: 12),
            ],

            // -------------------------------------------------------------
            // 3. PRODUCT CARDS
            // -------------------------------------------------------------
            if (displayed.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.space8),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.inventory_2_outlined, size: 48, color: AppColors.textMuted),
                      const SizedBox(height: AppSpacing.space2),
                      Text(
                        isNaturalListing
                            ? 'No products available in ${_getCategoryDisplayName(_selectedCategory)}.'
                            : 'No items match your filter in ${_getCategoryDisplayName(_selectedCategory)}.',
                        style: AppTypography.heading3,
                        textAlign: TextAlign.center,
                      ),
                      if (!isNaturalListing) ...[
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _dietFilter = 'ALL';
                              _selectedMoreFilters.clear();
                              _sortOption = 'RELEVANCE';
                            });
                            widget.onDietFilterChanged?.call('ALL');
                          },
                          child: const Text('Reset All Filters', style: TextStyle(color: AppColors.digitalLavender, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else if (isDesktop)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: AppSpacing.space4,
                  mainAxisSpacing: AppSpacing.space4,
                  mainAxisExtent: displayed.every((p) => p.isNaturalProduct) ? 168 : 200,
                ),
                itemCount: displayed.length,
                itemBuilder: (context, index) {
                  final product = displayed[index];
                  if (product.isNaturalProduct) {
                    return NaturalProductCard(
                      product: product,
                      layout: NaturalProductCardLayout.listRow,
                      onAddToCart: widget.onAddToCart,
                      onOpenDetail: _openProductDetail,
                      isSaved: _isProductSaved(product),
                      onToggleSave: widget.onToggleSavedProduct != null
                          ? () => widget.onToggleSavedProduct!(product)
                          : null,
                    );
                  }
                  return HotPicksProductCard(
                    product: product,
                    layout: ProductCardLayout.listRow,
                    onAddToCart: widget.onAddToCart,
                    onOpenDetail: _openProductDetail,
                    isSaved: _isProductSaved(product),
                    onToggleSave: widget.onToggleSavedProduct != null
                        ? () => widget.onToggleSavedProduct!(product)
                        : null,
                  );
                },
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: displayed.length,
                separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.space3),
                itemBuilder: (context, index) {
                  final product = displayed[index];
                  if (product.isNaturalProduct) {
                    return NaturalProductCard(
                      product: product,
                      layout: NaturalProductCardLayout.listRow,
                      onAddToCart: widget.onAddToCart,
                      onOpenDetail: _openProductDetail,
                      isSaved: _isProductSaved(product),
                      onToggleSave: widget.onToggleSavedProduct != null
                          ? () => widget.onToggleSavedProduct!(product)
                          : null,
                    );
                  }
                  return HotPicksProductCard(
                    product: product,
                    layout: ProductCardLayout.listRow,
                    onAddToCart: widget.onAddToCart,
                    onOpenDetail: _openProductDetail,
                    isSaved: _isProductSaved(product),
                    onToggleSave: widget.onToggleSavedProduct != null
                        ? () => widget.onToggleSavedProduct!(product)
                        : null,
                  );
                },
              ),
            SizedBox(
              height: widget.isEmbedded
                  ? (widget.cartItems.isNotEmpty ? 168 : 120)
                  : (widget.cartItems.isNotEmpty ? 104 : 36),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStandaloneFloatingCartBar(BuildContext context) {
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSafe + 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: SaladovaFloatingCartBar(
              cartItems: widget.cartItems,
              onTap: widget.onOpenCart,
              onRemoveItem: widget.onRemoveCartItem,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // DROPDOWN 1: DIETARY TYPE (All, Veg, Non-Veg)
  // -------------------------------------------------------------
  Widget _buildDietaryTypeDropdown() {
    final isFiltered = _dietFilter != 'ALL';
    const String label = 'Dietary Type';

    return PopupMenuButton<String>(
      onSelected: (val) {
        setState(() {
          _dietFilter = val;
        });
        widget.onDietFilterChanged?.call(val);
      },
      offset: const Offset(0, 34),
      elevation: 6,
      color: AppColors.pureWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2DFEC), width: 1.0),
      ),
      itemBuilder: (context) => [
        _buildPopupRadioItem(
          value: 'ALL',
          title: 'All',
          isSelected: _dietFilter == 'ALL',
        ),
        _buildPopupRadioItem(
          value: 'VEG',
          title: 'Veg',
          isSelected: _dietFilter == 'VEG',
          dotColor: const Color(0xFF2E7D32),
        ),
        _buildPopupRadioItem(
          value: 'NON_VEG',
          title: 'Non-Veg',
          isSelected: _dietFilter == 'NON_VEG',
          dotColor: const Color(0xFFD32F2F),
        ),
      ],
      child: _buildFilterPill(
        label: label,
        isActive: isFiltered,
        leading: _dietFilter == 'VEG'
            ? _buildDietIndicator(const Color(0xFF2E7D32))
            : (_dietFilter == 'NON_VEG' ? _buildDietIndicator(const Color(0xFFD32F2F)) : null),
      ),
    );
  }

  // -------------------------------------------------------------
  // DROPDOWN 2: MORE FILTERS (Bestseller, Vegan, Gluten Free, Lactose Free, No Onion No Garlic)
  // -------------------------------------------------------------
  Widget _buildMoreFiltersDropdown() {
    final hasActive = _selectedMoreFilters.isNotEmpty;
    final String label = hasActive
        ? 'More Filters (${_selectedMoreFilters.length})'
        : 'More Filters';

    const options = [
      ('BESTSELLER', 'Bestseller'),
      ('VEGAN', 'Vegan'),
      ('GLUTEN_FREE', 'Gluten Free'),
      ('LACTOSE_FREE', 'Lactose Free'),
      ('NO_ONION_GARLIC', 'No Onion No Garlic'),
    ];

    return PopupMenuButton<String>(
      onSelected: (val) {
        setState(() {
          if (val == 'CLEAR_ALL') {
            _selectedMoreFilters.clear();
          } else {
            if (_selectedMoreFilters.contains(val)) {
              _selectedMoreFilters.remove(val);
            } else {
              _selectedMoreFilters.add(val);
            }
          }
        });
      },
      offset: const Offset(0, 34),
      elevation: 6,
      color: AppColors.pureWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2DFEC), width: 1.0),
      ),
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: hasActive,
          value: 'CLEAR_ALL',
          height: 38,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'More Filters',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF272139),
                ),
              ),
              if (hasActive)
                const Text(
                  'Clear All',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFFF866B),
                  ),
                ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        ...options.map((opt) {
          final isSelected = _selectedMoreFilters.contains(opt.$1);
          return PopupMenuItem<String>(
            value: opt.$1,
            height: 42,
            child: Row(
              children: [
                Icon(
                  isSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  size: 19,
                  color: isSelected ? const Color(0xFF500073) : const Color(0xFF9E9AA7),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    opt.$2,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? const Color(0xFF500073) : const Color(0xFF272139),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
      child: _buildFilterPill(
        label: label,
        isActive: hasActive,
      ),
    );
  }

  // -------------------------------------------------------------
  // DROPDOWN 3: SORT BY (8 Sorting options)
  // -------------------------------------------------------------
  Widget _buildSortByDropdown() {
    final isFiltered = _sortOption != 'RELEVANCE';
    const String label = 'Sort By';

    const sortOptions = [
      ('RELEVANCE', 'Relevance (Default)'),
      ('PROTEIN_HIGH', 'Protein: High to Low'),
      ('CALORIES_LOW', 'Calories: Low to High'),
      ('CARBS_LOW', 'Carbs: Low to High'),
      ('FIBRE_HIGH', 'Fibre: High to Low'),
      ('FAT_LOW', 'Fat: Low to High'),
      ('PRICE_LOW', 'Price: Low to High'),
      ('PRICE_HIGH', 'Price: High to Low'),
    ];

    return PopupMenuButton<String>(
      onSelected: (val) {
        setState(() {
          _sortOption = val;
        });
      },
      offset: const Offset(0, 34),
      elevation: 6,
      color: AppColors.pureWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2DFEC), width: 1.0),
      ),
      itemBuilder: (context) => [
        const PopupMenuItem<String>(
          enabled: false,
          height: 36,
          child: Text(
            'Sort By',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF272139),
            ),
          ),
        ),
        const PopupMenuDivider(height: 1),
        ...sortOptions.map((opt) {
          final isSelected = _sortOption == opt.$1;
          return _buildPopupRadioItem(
            value: opt.$1,
            title: opt.$2,
            isSelected: isSelected,
          );
        }),
      ],
      child: _buildFilterPill(
        label: label,
        isActive: isFiltered,
        leading: isFiltered
            ? _buildDietIndicator(const Color(0xFF500073))
            : null,
      ),
    );
  }

  // -------------------------------------------------------------
  // COMPACT FILTER PILL & ITEM BUILDERS
  // -------------------------------------------------------------
  Widget _buildFilterPill({
    required String label,
    required bool isActive,
    Widget? leading,
  }) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFFF3EDF7) : const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? AppColors.selectedBorder : const Color(0xFFE5E0EE),
          width: isActive ? 1.0 : 0.7,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading,
            const SizedBox(width: 3.5),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                color: isActive ? const Color(0xFF500073) : const Color(0xFF272139),
                letterSpacing: -0.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 13.5,
            color: isActive ? const Color(0xFF500073) : const Color(0xFF756F86),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _buildPopupRadioItem({
    required String value,
    required String title,
    required bool isSelected,
    Color? dotColor,
  }) {
    return PopupMenuItem<String>(
      value: value,
      height: 40,
      child: Row(
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? const Color(0xFF500073) : const Color(0xFF272139),
              ),
            ),
          ),
          if (isSelected)
            const Icon(
              Icons.check_rounded,
              size: 18,
              color: Color(0xFF500073),
            ),
        ],
      ),
    );
  }

  Widget _buildDietIndicator(Color color) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _categoryTabPill({
    required String code,
    required String label,
    required int count,
    required IconData icon,
  }) {
    final isSelected = _selectedCategory.toUpperCase() == code.toUpperCase();
    return InkWell(
      onTap: () {
        setState(() {
          _selectedCategory = code;
        });
        widget.onCategoryChanged?.call(code);
      },
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF500073) : const Color(0xFFF8F7FA),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? AppColors.selectedBorder : const Color(0xFFECE7F4),
            width: isSelected ? 1.2 : 0.7,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF500073).withValues(alpha: 0.18),
                    blurRadius: 5,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : const Color(0xFF500073),
            ),
            const SizedBox(width: 5),
            Text(
              '$label ($count)',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF272139),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
