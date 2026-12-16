import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/catalog_item.dart';
import '../widgets/hot_picks_product_card.dart';

/// Shows the premium product customization sheet.
void showProductCustomizationSheet(
  BuildContext context,
  CatalogProduct product,
  Function(CatalogProduct product, int quantity)? onAddToCart,
) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    enableDrag: false,
    builder: (ctx) => ProductCustomizationSheet(
      product: product,
      onAddToCart: onAddToCart,
    ),
  );
}

/// Model for optional add-on customization items across categories.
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

  factory CustomizationAddOnItem.fromJson(Map<String, dynamic> json) {
    return CustomizationAddOnItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      categoryKey: (json['categoryKey'] ?? 'TOPPINGS').toString(),
      websiteSubCategory:
          (json['websiteSubCategory'] ?? 'FRESH_VEGGIES').toString(),
      grams: (json['grams'] as num?)?.toInt() ?? 40,
      price: (json['price'] as num?)?.toDouble() ?? 35.0,
      imagePath: (json['imagePath'] ?? '').toString(),
      isVeg: json['isVeg'] != false,
    );
  }
}

class ProductCustomizationSheet extends StatefulWidget {
  final CatalogProduct product;
  final Function(CatalogProduct product, int quantity)? onAddToCart;

  static List<CustomizationAddOnItem> liveAddOns = const [];

  static void setLiveAddOns(List<dynamic> raw) {
    final parsed = raw
        .whereType<Map<String, dynamic>>()
        .where((e) => e['isActive'] != false)
        .map(CustomizationAddOnItem.fromJson)
        .where((e) => e.name.isNotEmpty)
        .toList();
    if (parsed.isNotEmpty) {
      liveAddOns = parsed;
    }
  }

  const ProductCustomizationSheet({
    super.key,
    required this.product,
    this.onAddToCart,
  });

  @override
  State<ProductCustomizationSheet> createState() => _ProductCustomizationSheetState();
}

class _ProductCustomizationSheetState extends State<ProductCustomizationSheet> {
  int _saladQuantity = 1;

  /// Currently selected add-on category key.
  String _selectedCategoryKey = 'TOPPINGS';

  /// Tracks selected add-on quantities across all categories.
  /// Key: add-on item id, Value: quantity (0 = unselected).
  final Map<String, int> _selectedAddOnCounts = {};

  List<Map<String, String>> get _categories {
    final base = <Map<String, String>>[
      if (_effectiveAddOns.any((a) => a.categoryKey == 'VEGGIES'))
        {'key': 'VEGGIES', 'label': 'Extra Veggies'},
      {'key': 'TOPPINGS', 'label': 'Extra Toppings'},
      {'key': 'PROTEIN', 'label': 'Extra Protein'},
      {'key': 'CHEESE', 'label': 'Extra Cheese'},
      {'key': 'FRUITS_NUTS', 'label': 'Extra Fruits & Nuts'},
      {'key': 'DIPS', 'label': 'Extra Dips'},
    ];
    return base;
  }

  /// Master list of all available optional add-on items across the 6 categories.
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

  /// Filters add-on items for the selected category.
  /// In accordance with Section 3, items already included in the selected salad are excluded.
  List<CustomizationAddOnItem> get _baseAddOns =>
      ProductCustomizationSheet.liveAddOns.isNotEmpty
          ? ProductCustomizationSheet.liveAddOns
          : _allAddOns;

  List<CustomizationAddOnItem> get _effectiveAddOns {
    final recipeAddOns = widget.product.ingredientBreakdown
        .where((ing) =>
            (ing.grams > 0 || ing.extraPrice > 0) &&
            (ing.groupKey.isNotEmpty || ing.extraPrice > 0))
        .map((ing) {
      final matched = _baseAddOns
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
    return _baseAddOns;
  }

  List<CustomizationAddOnItem> _getFilteredAddOns() {
    final recipeFiltered = _effectiveAddOns
        .where((addon) => addon.categoryKey == _selectedCategoryKey)
        .toList();
    if (widget.product.ingredientBreakdown.any((ing) =>
        (ing.grams > 0 || ing.extraPrice > 0) &&
        (ing.groupKey.isNotEmpty || ing.extraPrice > 0))) {
      return recipeFiltered;
    }

    final assignedIds = widget.product.assignedAddOnIds;
    if (assignedIds.isNotEmpty) {
      final assignedSet = assignedIds.toSet();
      return recipeFiltered
          .where((addon) => assignedSet.contains(addon.id))
          .toList();
    }

    final includedNames = widget.product.ingredientBreakdown.map((i) => i.name.toLowerCase()).toList();
    if (includedNames.isEmpty) {
      includedNames.addAll(widget.product.ingredients.map((i) => i.toLowerCase()));
    }

    return _effectiveAddOns.where((addon) {
      if (addon.categoryKey != _selectedCategoryKey) return false;

      // Fallback when product has no explicit assignedAddOnIds yet
      final isAlreadyIncluded = includedNames.any((inc) {
        final lowerAddon = addon.name.toLowerCase();
        return inc.contains(lowerAddon) || lowerAddon.contains(inc);
      });
      return !isAlreadyIncluded;
    }).toList();
  }

  /// Calculates total charges from all selected add-ons across categories.
  double get _extraCharges {
    double total = 0.0;
    for (final addon in _effectiveAddOns) {
      final count = _selectedAddOnCounts[addon.id] ?? 0;
      total += (addon.price * count);
    }
    return total;
  }

  /// Total extra weight added to the salad in grams.
  int get _extraWeightGrams {
    int weight = 0;
    for (final addon in _allAddOns) {
      final count = _selectedAddOnCounts[addon.id] ?? 0;
      weight += (addon.grams * count);
    }
    return weight;
  }

  /// Single salad unit price including add-ons.
  double get _unitPrice => widget.product.price + _extraCharges;

  /// Final total price for the selected quantity of salads.
  double get _finalTotal => _unitPrice * _saladQuantity;

  /// Formats summary of active add-on customizations.
  List<String> get _activeCustomizations {
    final list = <String>[];
    for (final addon in _allAddOns) {
      final count = _selectedAddOnCounts[addon.id] ?? 0;
      if (count > 0) {
        list.add('${addon.name} (+${addon.grams * count}g)');
      }
    }
    return list;
  }

  int _countSelectedForCategory(String categoryKey) {
    int count = 0;
    for (final addon in _allAddOns) {
      if (addon.categoryKey == categoryKey) {
        count += (_selectedAddOnCounts[addon.id] ?? 0);
      }
    }
    return count;
  }

  void _handleAddToCart() {
    final customAddOns = _activeCustomizations;
    CatalogProduct productToAdd = widget.product;

    if (customAddOns.isNotEmpty) {
      productToAdd = widget.product.copyWith(
        id: '${widget.product.id}-custom-${DateTime.now().millisecondsSinceEpoch}',
        price: _unitPrice,
        totalWeightGrams: widget.product.totalWeightGrams + _extraWeightGrams,
        portion: '${widget.product.totalWeightGrams + _extraWeightGrams}g portion (Customized)',
        tag: 'CUSTOMIZED • +₹${_extraCharges.toStringAsFixed(0)}',
      );
    }

    widget.onAddToCart?.call(productToAdd, _saladQuantity);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final currentAddOns = _getFilteredAddOns();
    final screenWidth = MediaQuery.of(context).size.width;
    // Responsive 3-column layout (switches to 4 columns on wider tablet displays)
    final crossAxisCount = screenWidth > 600 ? 4 : 3;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          // -------------------------------------------------------------
          // MODAL TOP BAR (Drag handle + Close button)
          // -------------------------------------------------------------
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(width: 32),
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCD7E6),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF272139), size: 22),
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Close',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              ],
            ),
          ),

          // -------------------------------------------------------------
          // SCROLLABLE CONTENT AREA
          // -------------------------------------------------------------
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. PRODUCT IMAGE HERO
                  Container(
                    height: 185,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF272139).withValues(alpha: 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SaladovaImage.asset(
                          p.imagePath,
                          fit: BoxFit.cover,
                        ),

                        // Prominent Veg / Non-Veg Indicator at Top-Left
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(7),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DietarySymbol(
                                  isVeg: p.isVeg,
                                  size: 16.0,
                                ),
                                const SizedBox(width: 4.5),
                                Text(
                                  p.isVeg ? 'Veg' : 'Non-Veg',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: p.isVeg ? const Color(0xFF0F8A43) : const Color(0xFFC62828),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Tag Badge at Top-Right
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF500073).withValues(alpha: 0.90),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              p.tag,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),

                        // Total Portion Weight Badge at Bottom-Right
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFE5E0EE).withValues(alpha: 0.8),
                                width: 0.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.scale_rounded, size: 12, color: Color(0xFF500073)),
                                const SizedBox(width: 3),
                                Text(
                                  '${p.totalWeightGrams} g',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF272139),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 2. PRODUCT NAME AND BASE PRICE (Title first, Base Price directly below)
                  Text(
                    p.name,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF272139),
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '₹${p.price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF500073),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Base Price',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF8C869B),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // 3. PRODUCT METADATA INFO ROW (Veg Symbol, Weight Icon, Protein Icon)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FD),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFECE7F4), width: 1.0),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        // Dietary Type Indicator
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DietarySymbol(isVeg: p.isVeg, size: 14.5),
                            const SizedBox(width: 4),
                            Text(
                              p.isVeg ? 'Pure Veg' : 'Non-Veg',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF272139),
                              ),
                            ),
                          ],
                        ),
                        Container(width: 1, height: 14, color: const Color(0xFFE2DFEC)),

                        // Portion Weight with Weight Icon
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.scale_rounded, size: 14, color: Color(0xFF500073)),
                            const SizedBox(width: 3),
                            Text(
                              '${p.totalWeightGrams} g',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF272139),
                              ),
                            ),
                          ],
                        ),
                        Container(width: 1, height: 14, color: const Color(0xFFE2DFEC)),

                        // Protein Value with Protein Icon
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.bolt_rounded, size: 15, color: Color(0xFF500073)),
                            const SizedBox(width: 2),
                            Text(
                              '${p.protein.toStringAsFixed(0)} g Protein',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF272139),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // 4. FULL PRODUCT DESCRIPTION (Without truncation)
                  Text(
                    p.description,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF5A5469),
                      height: 1.45,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 5. COMPLETE NUTRITION DETAILS (All 5 values with icons & units)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F7FC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFECE7F4), width: 1.0),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildNutritionItem(
                          icon: Icons.local_fire_department_rounded,
                          iconColor: const Color(0xFFFF866B),
                          label: 'CALORIES',
                          value: '${p.calories}',
                          unit: 'kcal',
                        ),
                        _buildNutritionDivider(),
                        _buildNutritionItem(
                          icon: Icons.fitness_center_rounded,
                          iconColor: const Color(0xFF500073),
                          label: 'PROTEIN',
                          value: p.protein.toStringAsFixed(0),
                          unit: 'g',
                        ),
                        _buildNutritionDivider(),
                        _buildNutritionItem(
                          icon: Icons.grain_rounded,
                          iconColor: const Color(0xFFD99B26),
                          label: 'CARBS',
                          value: p.carbs.toStringAsFixed(0),
                          unit: 'g',
                        ),
                        _buildNutritionDivider(),
                        _buildNutritionItem(
                          icon: Icons.opacity_rounded,
                          iconColor: const Color(0xFFE25252),
                          label: 'FAT',
                          value: p.fats.toStringAsFixed(1),
                          unit: 'g',
                        ),
                        _buildNutritionDivider(),
                        _buildNutritionItem(
                          icon: Icons.eco_rounded,
                          iconColor: const Color(0xFF4CAF50),
                          label: 'FIBRE',
                          value: p.fibre.toStringAsFixed(1),
                          unit: 'g',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  const Divider(height: 1, color: Color(0xFFEBE7F2)),
                  const SizedBox(height: 14),

                  // ---------------------------------------------------------
                  // 6. ADD-ON CATEGORY TABS (6 HORIZONTALLY SCROLLABLE TABS)
                  // ---------------------------------------------------------
                  const Text(
                    'Customize Your Salad',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF272139),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Select optional add-ons across categories to build your bowl',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF8C869B),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Horizontally scrollable category pills
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 7),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final isSelected = cat['key'] == _selectedCategoryKey;
                        final countSelected = _countSelectedForCategory(cat['key']!);

                        return InkWell(
                          onTap: () {
                            setState(() {
                              _selectedCategoryKey = cat['key']!;
                            });
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF500073)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.selectedBorder
                                    : const Color(0xFFE2DFEC),
                                width: 1.0,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF500073).withValues(alpha: 0.25),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1.5),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  cat['label']!,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    color: isSelected ? Colors.white : const Color(0xFF5A5469),
                                  ),
                                ),
                                if (countSelected > 0) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFFFF866B)
                                          : const Color(0xFF500073),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$countSelected',
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ---------------------------------------------------------
                  // 7. COMPACT 3-COLUMN RESPONSIVE GRID OF CIRCULAR ADD-ON CARDS
                  // ---------------------------------------------------------
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 154,
                    ),
                    itemCount: currentAddOns.length,
                    itemBuilder: (context, index) {
                      final item = currentAddOns[index];
                      final count = _selectedAddOnCounts[item.id] ?? 0;

                      return _CircularAddOnCard(
                        item: item,
                        count: count,
                        onChanged: (newCount) {
                          setState(() {
                            if (newCount <= 0) {
                              _selectedAddOnCounts.remove(item.id);
                            } else {
                              _selectedAddOnCounts[item.id] = newCount;
                            }
                          });
                        },
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // ---------------------------------------------------------
                  // 8. REAL-TIME PRICING BREAKDOWN CARD
                  // ---------------------------------------------------------
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FD),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFECE7F4), width: 1.0),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Original Salad Base Price',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                color: Color(0xFF6E687E),
                              ),
                            ),
                            Text(
                              '₹${p.price.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF272139),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Selected Add-ons Total',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                color: Color(0xFF6E687E),
                              ),
                            ),
                            Text(
                              '+ ₹${_extraCharges.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _extraCharges > 0
                                    ? const Color(0xFF500073)
                                    : const Color(0xFF8C869B),
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Divider(height: 1, color: Color(0xFFEBE7F2)),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Customized Price (per salad)',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF272139),
                              ),
                            ),
                            Text(
                              '₹${_unitPrice.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF500073),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '* Demonstrative add-on quantities and pricing ready for future Admin CMS configuration.',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 9.5,
                              fontStyle: FontStyle.italic,
                              color: Color(0xFF9E98AD),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // -------------------------------------------------------------
          // 9. FIXED BOTTOM ACTION AREA (Quantity Stepper + Add to Bag Button)
          // -------------------------------------------------------------
          Builder(
            builder: (context) {
              final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
              final padBottom = MediaQuery.paddingOf(context).bottom;
              final bottomInset = viewBottom > padBottom ? viewBottom : padBottom;
              return Container(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomInset),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: const Border(
                    top: BorderSide(color: Color(0xFFECE7F4), width: 1.0),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: Row(
              children: [
                // A. Quantity Selector Stepper
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF8FD),
                    border: Border.all(color: const Color(0xFFDCD7E6), width: 1.0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove, size: 16),
                        color: _saladQuantity > 1 ? const Color(0xFF272139) : const Color(0xFFBBB6C8),
                        onPressed: _saladQuantity > 1
                            ? () => setState(() => _saladQuantity--)
                            : null,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '$_saladQuantity',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF272139),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add, size: 16),
                        color: const Color(0xFF272139),
                        onPressed: () => setState(() => _saladQuantity++),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 14),

                // B. Prominent Coral Add to Bag Button
                Expanded(
                  child: ElevatedButton(
                    onPressed: _handleAddToCart,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF866B),
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shadowColor: const Color(0xFFFF866B).withValues(alpha: 0.4),
                      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Add to Bag',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '₹${_finalTotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionItem({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required String unit,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: iconColor),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF272139),
              ),
            ),
            const SizedBox(width: 1),
            Text(
              unit,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 8.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF7B7589),
              ),
            ),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 8,
            fontWeight: FontWeight.w600,
            color: Color(0xFF8C869B),
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildNutritionDivider() {
    return Container(
      width: 1,
      height: 26,
      color: const Color(0xFFE5E0EE),
    );
  }
}

/// Compact visual card featuring a perfect circular image for the 3-column add-on grid.
class _CircularAddOnCard extends StatelessWidget {
  final CustomizationAddOnItem item;
  final int count;
  final ValueChanged<int> onChanged;

  const _CircularAddOnCard({
    required this.item,
    required this.count,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = count > 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(5, 7, 5, 7),
      decoration: BoxDecoration(
        color: isSelected
            ? const Color(0xFF500073).withValues(alpha: 0.03)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? AppColors.selectedBorder
              : const Color(0xFFECE7F4),
          width: isSelected ? 1.4 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 1. PERFECT CIRCULAR INGREDIENT IMAGE
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFF9F7FC),
              border: Border.all(
                color: isSelected
                    ? AppColors.selectedBorder
                    : const Color(0xFFEBE7F2),
                width: isSelected ? 1.5 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 3,
                  offset: const Offset(0, 1.5),
                ),
              ],
            ),
            child: ClipOval(
              child: SaladovaImage.asset(
                item.imagePath,
                fit: BoxFit.cover,
              ),
            ),
          ),

          const SizedBox(height: 4),

          // 2. PRODUCT NAME (Fixed 26px height, 2 lines max, centered)
          SizedBox(
            height: 26,
            child: Center(
              child: Text(
                item.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF272139),
                  height: 1.2,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),

          // 3. BOTTOM INFORMATION ROW (Left: Weight or quantity, Right: Additional price)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '${item.grams} g',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF8C869B),
                  ),
                ),
                Text(
                  '+ ₹${item.price.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF500073),
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 3),

          // 5. ADD / QUANTITY SELECTION CONTROL
          if (count == 0)
            SizedBox(
              width: double.infinity,
              height: 24,
              child: OutlinedButton(
                onPressed: () => onChanged(1),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF866B),
                  side: const BorderSide(color: Color(0xFFFF866B), width: 1.1),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(40, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, size: 12, color: Color(0xFFFF866B)),
                    SizedBox(width: 1),
                    Text(
                      'Add',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF866B),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              height: 24,
              decoration: BoxDecoration(
                color: const Color(0xFF500073),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: () => onChanged(count - 1),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      child: Icon(Icons.remove, size: 12, color: Colors.white),
                    ),
                  ),
                  Text(
                    '$count',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  InkWell(
                    onTap: () => onChanged(count + 1),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      child: Icon(Icons.add, size: 12, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
