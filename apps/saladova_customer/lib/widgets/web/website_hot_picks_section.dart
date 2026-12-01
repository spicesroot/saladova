import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../models/website_section_config.dart';
import '../hot_picks_product_card.dart';

/// Spacious Website-only "HOT PICKS" product showcase section.
/// Preserves all existing CatalogProduct data, prices, customization sheets,
/// and cart callbacks without altering shared Mobile App widgets.
class WebsiteHotPicksSection extends StatelessWidget {
  final WebsiteHotPicksSectionConfig config;
  final List<CatalogProduct> products;
  final Function(CatalogProduct, int) onAddToCart;
  final Function(CatalogProduct) onOpenDetail;
  final bool Function(CatalogProduct) isProductSaved;
  final ValueChanged<CatalogProduct> onToggleSave;
  final VoidCallback? onExploreAllSalads;

  const WebsiteHotPicksSection({
    super.key,
    this.config = WebsiteHotPicksSectionConfig.defaults,
    required this.products,
    required this.onAddToCart,
    required this.onOpenDetail,
    required this.isProductSaved,
    required this.onToggleSave,
    this.onExploreAllSalads,
  });

  List<CatalogProduct> _resolveProducts() {
    if (config.selectedProductIds.isEmpty) return products;
    final byId = {for (final p in products) p.id: p};
    final selected = <CatalogProduct>[];
    for (final id in config.selectedProductIds) {
      final match = byId[id];
      if (match != null) selected.add(match);
    }
    return selected.isNotEmpty ? selected : products;
  }

  @override
  Widget build(BuildContext context) {
    if (!config.isVisible) return const SizedBox.shrink();
    final items = _resolveProducts();
    if (items.isEmpty) return const SizedBox.shrink();

    final media = MediaQuery.of(context);
    final width = media.size.width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;

    final eyebrowSize = (width * 0.0115).clamp(12.5, 16.0);
    final headingSize = (width * 0.044).clamp(32.0, 62.0);
    final supportingSize = (width * 0.013).clamp(14.5, 18.0);

    final horizontalPad = isDesktop ? 64.0 : (isTablet ? 36.0 : 20.0);
    final verticalPad = isDesktop ? 88.0 : (isTablet ? 68.0 : 52.0);

    final columns = width >= 1180
        ? math.min(4, items.length)
        : (width >= 860 ? math.min(3, items.length) : (width >= 560 ? 2 : 1));
    final colGap = isDesktop ? 28.0 : 20.0;
    final rowGap = isDesktop ? 32.0 : 24.0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: config.backgroundColor,
        image: (config.backgroundImagePath != null &&
                config.backgroundImagePath!.isNotEmpty)
            ? DecorationImage(
                image: AssetImage(config.backgroundImagePath!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: verticalPad,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Centered Section Eyebrow & Headline matching Website Typography Hierarchy
              Text(
                config.eyebrow,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: eyebrowSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.6,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                config.heading,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: headingSize,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.3,
                  height: 1.02,
                  color: AppColors.brandPurple,
                ),
              ),
              if (config.supportingContent.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Text(
                    config.supportingContent,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: supportingSize,
                      fontWeight: FontWeight.w400,
                      height: 1.55,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
              SizedBox(height: isDesktop ? 52 : 36),

              // 2. Responsive Product Grid with Balanced Spacing
              _buildGrid(items, columns, colGap, rowGap),

              if (onExploreAllSalads != null) ...[
                SizedBox(height: isDesktop ? 44 : 32),
                OutlinedButton.icon(
                  onPressed: onExploreAllSalads,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brandPurple,
                    side: const BorderSide(
                      color: AppColors.selectedBorder,
                      width: 1.3,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Text(
                    'VIEW FULL SALAD MENU',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                  label: const Icon(Icons.arrow_forward_rounded, size: 18),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrid(
    List<CatalogProduct> items,
    int columns,
    double colGap,
    double rowGap,
  ) {
    final rows = <List<CatalogProduct>>[];
    for (var i = 0; i < items.length; i += columns) {
      rows.add(items.sublist(i, math.min(i + columns, items.length)));
    }

    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) SizedBox(height: rowGap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < columns; c++) ...[
                  if (c > 0) SizedBox(width: colGap),
                  if (c < rows[r].length)
                    Expanded(
                      child: _WebsiteHotPickCard(
                        product: rows[r][c],
                        isSaved: isProductSaved(rows[r][c]),
                        onToggleSave: () => onToggleSave(rows[r][c]),
                        onViewProduct: () => onOpenDetail(rows[r][c]),
                        onAddAction: (_) => onAddToCart(rows[r][c], 1),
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
    );
  }
}

class _WebsiteHotPickCard extends StatefulWidget {
  final CatalogProduct product;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onViewProduct;
  final void Function(BuildContext context) onAddAction;

  const _WebsiteHotPickCard({
    required this.product,
    required this.isSaved,
    required this.onToggleSave,
    required this.onViewProduct,
    required this.onAddAction,
  });

  @override
  State<_WebsiteHotPickCard> createState() => _WebsiteHotPickCardState();
}

class _WebsiteHotPickCardState extends State<_WebsiteHotPickCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final p = widget.product;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onViewProduct,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _hovered
                  ? AppColors.selectedBorder
                  : AppColors.borderSubtle,
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF272139)
                    .withValues(alpha: _hovered ? 0.10 : 0.045),
                blurRadius: _hovered ? 28 : 14,
                offset: Offset(0, _hovered ? 12 : 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Clean Photographic Top with Subtle Hover Zoom
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: (disableMotion || !_hovered) ? 1.0 : 1.04,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      child: SaladovaImage(
                        path: p.imagePath,
                        fit: BoxFit.cover,
                      ),
                    ),
                    // Top-right Save Wishlist Toggle
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Material(
                        color: AppColors.pureWhite.withValues(alpha: 0.94),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: widget.onToggleSave,
                          customBorder: const CircleBorder(),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              widget.isSaved
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: widget.isSaved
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

              // 2. Mobile-Reference Hierarchy: Veg+Protein -> Name -> Description -> 5-Col Macros -> Ingredients & Weights -> Price & Add
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          DietarySymbol(isVeg: p.isVeg, size: 18.0),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.fitness_center_rounded,
                            size: 14,
                            color: Color(0xFF500073),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${p.protein.toStringAsFixed(0)} g',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF272139),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      if (p.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          p.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            height: 1.4,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _WebsiteMacroPanel(product: p),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () => HotPicksProductCard.showIngredientBreakdownSheet(
                          context,
                          p,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFFE2DFEC),
                              width: 0.8,
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.eco_outlined,
                                    size: 13,
                                    color: Color(0xFF500073),
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'Ingredients & Weights',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF500073),
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 15,
                                color: Color(0xFF888299),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 12),
                      const Divider(height: 1, color: AppColors.borderSubtle),
                      const SizedBox(height: 12),

                      // 3. Price & Add CTA
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            '₹${p.price.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                          const Spacer(),
                          ElevatedButton.icon(
                            onPressed: () => widget.onAddAction(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.coral,
                              foregroundColor: AppColors.pureWhite,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              minimumSize: const Size(86, 40),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text(
                              'Add',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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
      ),
    );
  }
}

class _WebsiteMacroPanel extends StatelessWidget {
  final CatalogProduct product;

  const _WebsiteMacroPanel({required this.product});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F7FA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFECE8F2), width: 0.8),
      ),
      child: Row(
        children: [
          _MacroCell(label: 'CAL', value: '${product.calories}'),
          _MacroDivider(),
          _MacroCell(
            label: 'PROT',
            value: '${product.protein.toStringAsFixed(0)}g',
          ),
          _MacroDivider(),
          _MacroCell(
            label: 'CARB',
            value: '${product.carbs.toStringAsFixed(0)}g',
          ),
          _MacroDivider(),
          _MacroCell(
            label: 'FAT',
            value: '${product.fats.toStringAsFixed(0)}g',
          ),
          _MacroDivider(),
          _MacroCell(
            label: 'FIBRE',
            value: '${product.fibre.toStringAsFixed(0)}g',
          ),
        ],
      ),
    );
  }
}

class _MacroCell extends StatelessWidget {
  final String label;
  final String value;

  const _MacroCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF9C96AA),
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF272139),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 18,
      color: const Color(0xFFE6E1EE),
    );
  }
}
