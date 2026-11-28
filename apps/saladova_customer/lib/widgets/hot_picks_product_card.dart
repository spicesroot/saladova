import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/catalog_item.dart';
import '../screens/product_detail_sheet.dart';
import '../screens/product_customization_sheet.dart';

/// Layout variants for the Hot Picks product card:
/// - [carousel]: Used on the homepage (fixed width 272, top image, vertical content).
/// - [listRow]: Used on the Order page (vertical product list with square image on the right, all info on the left).
enum ProductCardLayout {
  carousel,
  listRow,
}

/// Unified, reusable product card component for SALADOVA.
///
/// Powers both:
/// 1. Homepage "HOT PICKS" horizontal carousel ([ProductCardLayout.carousel]).
/// 2. Customer App "Order page" vertical product list ([ProductCardLayout.listRow]).
///
/// Reuses exact same data, veg indicators, macros, ingredient breakdown sheet, and action handlers.
class HotPicksProductCard extends StatelessWidget {
  final CatalogProduct product;
  final ProductCardLayout layout;
  final Function(CatalogProduct, int)? onAddToCart;
  final Function(CatalogProduct)? onOpenDetail;
  final Function(CatalogProduct)? onOpenBreakdown;
  final double? width;
  final bool isSaved;
  final VoidCallback? onToggleSave;

  const HotPicksProductCard({
    super.key,
    required this.product,
    this.layout = ProductCardLayout.carousel,
    this.onAddToCart,
    this.onOpenDetail,
    this.onOpenBreakdown,
    this.width,
    this.isSaved = false,
    this.onToggleSave,
  });

  void _handleOpenDetail(BuildContext context) {
    if (onOpenDetail != null) {
      onOpenDetail!(product);
    } else if (product.isCustomizable) {
      showProductCustomizationSheet(context, product, onAddToCart);
    } else {
      showProductDetailSheet(context, product, onAddToCart);
    }
  }

  void _handleAdd(BuildContext context) {
    if (product.isCustomizable) {
      showProductCustomizationSheet(context, product, onAddToCart);
    } else {
      onAddToCart?.call(product, 1);
    }
  }

  void _handleOpenBreakdown(BuildContext context) {
    if (onOpenBreakdown != null) {
      onOpenBreakdown!(product);
    } else {
      showIngredientBreakdownSheet(context, product);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (layout == ProductCardLayout.listRow) {
      return _buildListRowCard(context);
    }
    return _buildCarouselCard(context);
  }

  // -------------------------------------------------------------
  // LAYOUT 1: HOMEPAGE CAROUSEL CARD (EXACT ORIGINAL PIXELS & SPECS)
  // -------------------------------------------------------------
  Widget _buildCarouselCard(BuildContext context) {
    return Container(
      width: width ?? 272,
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. FULL PRODUCT IMAGE (Top presentation)
          InkWell(
            onTap: () => _handleOpenDetail(context),
            child: SizedBox(
              height: 168,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SaladovaImage.asset(
                    product.imagePath,
                    fit: BoxFit.cover,
                  ),
                  if (onToggleSave != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: onToggleSave,
                          customBorder: const CircleBorder(),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              isSaved
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 16,
                              color: isSaved
                                  ? AppColors.coral
                                  : AppColors.darkCharcoal,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 2. CARD CONTENT AREA (Matches Order Page Info Arrangement without Description)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. PRODUCT TITLE (Poppins 16.5px, refined Medium w500, 2 lines)
                InkWell(
                  onTap: () => _handleOpenDetail(context),
                  child: SizedBox(
                    height: 44,
                    child: Text(
                      product.name,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF272139),
                        height: 1.22,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // 2. NUTRITION PANEL — Full width, equal spacing, matching Order page
                _buildNutritionPanel(verticalPadding: 6),
                const SizedBox(height: 10),

                // 3. INGREDIENTS & WEIGHTS ROW — Matching Order page format
                _buildIngredientsWeightsRow(context, verticalPadding: 5.5),
                const SizedBox(height: 14),

                // 4. BOTTOM INFORMATION ROW: Veg indicator & Protein on Left, Price & Add on Right
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: _buildVegAndProteinInfo()),
                    const SizedBox(width: 8),
                    Text(
                      '₹${product.price.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF272139),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => _handleAdd(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF866B),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: const Size(50, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 12, color: Colors.white),
                          SizedBox(width: 2),
                          Text('Add', style: TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // LAYOUT 2: ORDER PAGE VERTICAL PRODUCT-LIST CARD
  // Two-column layout: 55% Left content, 45% Right full-height image
  // -------------------------------------------------------------
  Widget _buildListRowCard(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEBE7F2), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF272139).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---------------------------------------------------------
            // LEFT SECTION: Product Information (55% Width)
            // ---------------------------------------------------------
            Expanded(
              flex: 55,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. Product Name (Font size reduced by 1px to 13.5, weight reduced to w500)
                    InkWell(
                      onTap: () => _handleOpenDetail(context),
                      child: Text(
                        product.name,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF272139),
                          height: 1.22,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // 2. Product Description (Max 2 lines with ellipsis truncation)
                    if (product.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        product.description,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF756F86),
                          height: 1.28,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 7),

                    // 3. Nutrition Panel: Full available width, equal spacing, proper alignment
                    _buildNutritionPanel(verticalPadding: 5),
                    const SizedBox(height: 6),

                    // 4. Ingredients & Weights Expandable Row (Only label & dropdown arrow, item count removed)
                    _buildIngredientsWeightsRow(context, verticalPadding: 4.5),
                    const SizedBox(height: 8),

                    // 5. Bottom Information Row: Veg indicator & Protein on Left, Price on Right
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: _buildVegAndProteinInfo()),
                        const SizedBox(width: 8),
                        Text(
                          '₹${product.price.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF272139),
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ---------------------------------------------------------
            // RIGHT SECTION: Full Product Image (45% Width)
            // ---------------------------------------------------------
            Expanded(
              flex: 45,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                    child: InkWell(
                      onTap: () => _handleOpenDetail(context),
                      child: SaladovaImage.asset(
                        product.imagePath,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),

                  if (onToggleSave != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: onToggleSave,
                          customBorder: const CircleBorder(),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              isSaved
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 16,
                              color: isSaved
                                  ? AppColors.coral
                                  : AppColors.darkCharcoal,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Portion weight badge positioned at the top-right corner of the image
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(6),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 4,
                            offset: const Offset(0, 1.5),
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFFE5E0EE).withValues(alpha: 0.8),
                          width: 0.6,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.scale_rounded,
                            size: 11.5,
                            color: Color(0xFF500073),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${product.totalWeightGrams} g',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF272139),
                              letterSpacing: -0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Coral + Add Button positioned inside bottom-right area of image
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: ElevatedButton(
                      onPressed: () => _handleAdd(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF866B),
                        foregroundColor: Colors.white,
                        elevation: 3,
                        shadowColor: Colors.black.withValues(alpha: 0.3),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: const Size(54, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 13, color: Colors.white),
                          SizedBox(width: 2),
                          Text(
                            'Add',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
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
  }

  Widget _buildExpandedMacroCol(String label, String value, String unit) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 8,
              fontWeight: FontWeight.w600,
              color: Color(0xFF756F86),
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 1.5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                text: value,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF272139),
                ),
                children: [
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 7.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF756F86),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // REUSABLE HELPER WIDGETS (Shared across Carousel & Order List)
  // -------------------------------------------------------------
  Widget _buildNutritionPanel({double verticalPadding = 5}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: verticalPadding),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F7FA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFECE8F2), width: 0.8),
      ),
      child: Row(
        children: [
          _buildExpandedMacroCol('CAL', product.calories.toString(), 'kcal'),
          _buildMacroDivider(height: 18),
          _buildExpandedMacroCol('PROT', product.protein.toStringAsFixed(0), 'g'),
          _buildMacroDivider(height: 18),
          _buildExpandedMacroCol('CARB', product.carbs.toStringAsFixed(0), 'g'),
          _buildMacroDivider(height: 18),
          _buildExpandedMacroCol('FAT', product.fats.toStringAsFixed(0), 'g'),
          _buildMacroDivider(height: 18),
          _buildExpandedMacroCol('FIBRE', product.fibre.toStringAsFixed(0), 'g'),
        ],
      ),
    );
  }

  Widget _buildIngredientsWeightsRow(BuildContext context, {double verticalPadding = 4.5}) {
    return InkWell(
      onTap: () => _handleOpenBreakdown(context),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 7, vertical: verticalPadding),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFE2DFEC), width: 0.8),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.eco_outlined, size: 12, color: Color(0xFF500073)),
                SizedBox(width: 4),
                Text(
                  'Ingredients & Weights',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF500073),
                  ),
                ),
              ],
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: Color(0xFF888299)),
          ],
        ),
      ),
    );
  }

  Widget _buildVegAndProteinInfo() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DietarySymbol(isVeg: product.isVeg, size: 18.0),
        const SizedBox(width: 8),
        const Icon(
          Icons.fitness_center_rounded,
          size: 14,
          color: Color(0xFF500073),
        ),
        const SizedBox(width: 4),
        Text(
          '${product.protein.toStringAsFixed(0)} g',
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF272139),
          ),
        ),
      ],
    );
  }

  Widget _buildMacroDivider({double height = 18}) {
    return Container(
      width: 1,
      height: height,
      color: const Color(0xFFE5E0EE),
    );
  }

  // -------------------------------------------------------------
  // MODAL SHEETS (Static helpers shared across Homepage & Order page)
  // -------------------------------------------------------------
  static void showProductDetailSheet(
    BuildContext context,
    CatalogProduct product,
    Function(CatalogProduct, int)? onAddToCart,
  ) {
    if (product.isCustomizable) {
      showProductCustomizationSheet(context, product, onAddToCart);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ProductDetailSheet(
        product: product,
        onAddToCart: onAddToCart ?? (_, __) {},
      ),
    );
  }

  static void showIngredientBreakdownSheet(
    BuildContext context,
    CatalogProduct product,
  ) {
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
}

/// Convenience alias matching HotPicksProductCard
typedef QuickPickProductCard = HotPicksProductCard;

/// Standard Dietary Type Symbol (Veg / Non-Veg Indicator)
class DietarySymbol extends StatelessWidget {
  final bool isVeg;
  final double size;
  const DietarySymbol({super.key, required this.isVeg, this.size = 15.0});

  @override
  Widget build(BuildContext context) {
    final color = isVeg ? const Color(0xFF2E7D32) : const Color(0xFF8B4513);
    final innerDotSize = size * 0.44;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.17),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(size * 0.2),
      ),
      child: Center(
        child: isVeg
            ? Container(
                width: innerDotSize,
                height: innerDotSize,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              )
            : CustomPaint(
                size: Size(innerDotSize, innerDotSize),
                painter: _TrianglePainter(color),
              ),
      ),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;
  const _TrianglePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path();
    path.moveTo(size.width / 2, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
