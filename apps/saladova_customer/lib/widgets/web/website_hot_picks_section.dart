import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../models/website_section_config.dart';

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
                      child: SaladovaImage.asset(
                        p.imagePath,
                        fit: BoxFit.cover,
                      ),
                    ),
                    // Top-left dietary indicator + tag
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: p.isVeg
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFFDC2626),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              alignment: Alignment.center,
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: p.isVeg
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                          ),
                          if (p.isHighProtein) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${p.protein.toStringAsFixed(0)}g Protein',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandPurple,
                                ),
                              ),
                            ),
                          ],
                        ],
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

              // 2. Intentional Content Hierarchy: Title -> Description -> Nutrition -> Price & Actions
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 17.5,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      if (p.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          p.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            height: 1.48,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      // Subtle single-row nutrition summary without heavy borders
                      Text(
                        '${p.calories} kcal  •  ${p.protein.toStringAsFixed(0)}g P  •  ${p.totalWeightGrams}g',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.brandPurple,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 16),
                      const Divider(height: 1, color: AppColors.borderSubtle),
                      const SizedBox(height: 14),

                      // 3. Price & Add / View Product Actions
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            '₹${p.price.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: widget.onViewProduct,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.brandPurple,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              minimumSize: const Size(0, 40),
                            ),
                            child: const Text(
                              'View',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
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
                              minimumSize: const Size(82, 40),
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
