import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../models/website_section_config.dart';

/// Spacious Website-only Natural Products Showcase combining:
/// 1. Category discovery (Natural Vinegar, Natural Spices, Natural Sauce, Natural Oil)
/// 2. Live category filter + matching Popular Natural Products showcase grid.
/// Complements WebsiteHotPicksSection without altering Mobile App widgets or data.
class WebsiteNaturalProductsShowcase extends StatefulWidget {
  final WebsiteNaturalProductsSectionConfig config;
  final List<CatalogProduct> products;
  final void Function(String code, String destinationTitle) onSelectCategory;
  final Function(CatalogProduct, int) onAddToCart;
  final Function(CatalogProduct) onOpenDetail;
  final bool Function(CatalogProduct) isProductSaved;
  final ValueChanged<CatalogProduct> onToggleSave;

  const WebsiteNaturalProductsShowcase({
    super.key,
    this.config = WebsiteNaturalProductsSectionConfig.defaults,
    required this.products,
    required this.onSelectCategory,
    required this.onAddToCart,
    required this.onOpenDetail,
    required this.isProductSaved,
    required this.onToggleSave,
  });

  @override
  State<WebsiteNaturalProductsShowcase> createState() =>
      _WebsiteNaturalProductsShowcaseState();
}

class _WebsiteNaturalProductsShowcaseState
    extends State<WebsiteNaturalProductsShowcase> {
  String _activeCategoryFilter = 'ALL';

  bool _matchesCategoryFilter(CatalogProduct p, String code) {
    if (code == 'ALL') return true;
    final catUpper = p.category.toUpperCase();
    final natUpper = (p.naturalCategory ?? '').toUpperCase();
    switch (code) {
      case 'VINEGAR':
        return catUpper == 'VINEGAR' ||
            natUpper == 'VINEGARS' ||
            p.name.toLowerCase().contains('vinegar');
      case 'SPICES':
        return catUpper == 'SPICES' ||
            catUpper == 'SPICES_ROOTS' ||
            natUpper == 'SPICES' ||
            p.name.toLowerCase().contains('sugar') ||
            p.name.toLowerCase().contains('spice');
      case 'SAUCE':
        return catUpper == 'SAUCE' ||
            natUpper == 'SAUCE' ||
            p.name.toLowerCase().contains('sauce');
      case 'OIL':
        return catUpper == 'OIL' ||
            natUpper == 'OILS' ||
            p.name.toLowerCase().contains('oil');
      default:
        return true;
    }
  }

  List<CatalogProduct> _resolveProducts() {
    var base = widget.products;
    if (widget.config.selectedProductIds.isNotEmpty) {
      final byId = {for (final p in widget.products) p.id: p};
      final chosen = <CatalogProduct>[];
      for (final id in widget.config.selectedProductIds) {
        final match = byId[id];
        if (match != null) chosen.add(match);
      }
      if (chosen.isNotEmpty) base = chosen;
    }

    if (_activeCategoryFilter == 'ALL') return base;
    return base
        .where((p) => _matchesCategoryFilter(p, _activeCategoryFilter))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.config.isVisible) return const SizedBox.shrink();

    final visibleCats =
        widget.config.categories.where((c) => c.isVisible).toList()
          ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final categories = visibleCats.isNotEmpty
        ? visibleCats
        : WebsiteNaturalProductsSectionConfig.defaults.categories;
    final displayedProducts = _resolveProducts();

    final media = MediaQuery.of(context);
    final width = media.size.width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;

    final eyebrowSize = (width * 0.0115).clamp(12.5, 16.0);
    final headingSize = (width * 0.042).clamp(30.0, 58.0);
    final supportingSize = (width * 0.013).clamp(14.5, 18.0);

    final horizontalPad = isDesktop ? 64.0 : (isTablet ? 36.0 : 20.0);
    final verticalPad = isDesktop ? 88.0 : (isTablet ? 68.0 : 52.0);

    final columns = width >= 1180
        ? math.min(4, displayedProducts.length.clamp(1, 4))
        : (width >= 860
            ? math.min(3, displayedProducts.length.clamp(1, 3))
            : (width >= 560 ? 2 : 1));
    final colGap = isDesktop ? 28.0 : 20.0;
    final rowGap = isDesktop ? 32.0 : 24.0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: widget.config.backgroundColor,
        border: const Border(
          top: BorderSide(color: AppColors.borderSubtle, width: 1.0),
        ),
        image: (widget.config.backgroundImagePath != null &&
                widget.config.backgroundImagePath!.isNotEmpty)
            ? DecorationImage(
                image: AssetImage(widget.config.backgroundImagePath!),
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
              // 1. Centered Section Eyebrow & Heading (Cohesive Website Scale)
              Text(
                widget.config.eyebrow,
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
                widget.config.heading,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: headingSize,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.2,
                  height: 1.04,
                  color: AppColors.brandPurple,
                ),
              ),
              if (widget.config.supportingContent.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 660),
                  child: Text(
                    widget.config.supportingContent,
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
              SizedBox(height: isDesktop ? 44 : 32),

              // 2. Centered Pantry Category Discovery Strip (Vinegar, Spices, Sauce, Oil -> dedicated pages)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: width >= 640
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < categories.length; i++) ...[
                            if (i > 0) SizedBox(width: isDesktop ? 40 : 24),
                            Expanded(
                              child: _NaturalCategoryCircle(
                                category: categories[i],
                                onTap: () => widget.onSelectCategory(
                                  categories[i].code,
                                  categories[i].destinationTitle,
                                ),
                              ),
                            ),
                          ],
                        ],
                      )
                    : Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 24,
                        runSpacing: 24,
                        children: categories
                            .map(
                              (cat) => SizedBox(
                                width: 136,
                                child: _NaturalCategoryCircle(
                                  category: cat,
                                  onTap: () => widget.onSelectCategory(
                                    cat.code,
                                    cat.destinationTitle,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
              ),
              SizedBox(height: isDesktop ? 44 : 32),

              // 3. Clean Interactive Pantry Filter Pills
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  _FilterChipButton(
                    label: 'All Pantry',
                    isSelected: _activeCategoryFilter == 'ALL',
                    onTap: () => setState(() => _activeCategoryFilter = 'ALL'),
                  ),
                  for (final cat in categories)
                    _FilterChipButton(
                      label: cat.title,
                      isSelected: _activeCategoryFilter == cat.code,
                      onTap: () => setState(
                        () => _activeCategoryFilter = cat.code,
                      ),
                    ),
                ],
              ),
              SizedBox(height: isDesktop ? 40 : 28),

              // 4. Complementary Clean Studio Showcase Grid
              if (displayedProducts.isNotEmpty)
                _buildProductGrid(displayedProducts, columns, colGap, rowGap)
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'Explore our ${categories.firstWhere((c) => c.code == _activeCategoryFilter, orElse: () => categories.first).title} collection inside the category view.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductGrid(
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
                      child: _WebsiteNaturalProductCard(
                        product: rows[r][c],
                        isSaved: widget.isProductSaved(rows[r][c]),
                        onToggleSave: () => widget.onToggleSave(rows[r][c]),
                        onAddToCart: widget.onAddToCart,
                        onOpenDetail: widget.onOpenDetail,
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

class _NaturalCategoryCircle extends StatefulWidget {
  final WebsiteNaturalCategoryConfig category;
  final VoidCallback onTap;

  const _NaturalCategoryCircle({
    required this.category,
    required this.onTap,
  });

  @override
  State<_NaturalCategoryCircle> createState() => _NaturalCategoryCircleState();
}

class _NaturalCategoryCircleState extends State<_NaturalCategoryCircle> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: (disableMotion || !_hovered) ? 1.0 : 1.05,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: Container(
                width: 112,
                height: 112,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFBF9FE),
                  border: Border.all(
                    color: _hovered
                        ? AppColors.brandPurple.withValues(alpha: 0.35)
                        : AppColors.borderSubtle,
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black
                          .withValues(alpha: _hovered ? 0.09 : 0.04),
                      blurRadius: _hovered ? 18 : 10,
                      offset: Offset(0, _hovered ? 6 : 3),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    widget.category.imagePath,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.category.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.25,
                color: AppColors.darkCharcoal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChipButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.brandPurple : AppColors.pureWhite,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected
                  ? AppColors.brandPurple
                  : AppColors.borderSubtle,
              width: 1.0,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? AppColors.pureWhite : AppColors.darkCharcoal,
            ),
          ),
        ),
      ),
    );
  }
}

class _WebsiteNaturalProductCard extends StatefulWidget {
  final CatalogProduct product;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final Function(CatalogProduct, int) onAddToCart;
  final Function(CatalogProduct) onOpenDetail;

  const _WebsiteNaturalProductCard({
    required this.product,
    required this.isSaved,
    required this.onToggleSave,
    required this.onAddToCart,
    required this.onOpenDetail,
  });

  @override
  State<_WebsiteNaturalProductCard> createState() =>
      _WebsiteNaturalProductCardState();
}

class _WebsiteNaturalProductCardState
    extends State<_WebsiteNaturalProductCard> {
  NaturalPackSizeOption? _selectedPackSize;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _selectedPackSize = widget.product.defaultPackSizeOption;
  }

  @override
  void didUpdateWidget(_WebsiteNaturalProductCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.product.id != oldWidget.product.id ||
        widget.product.packSizes.length != oldWidget.product.packSizes.length) {
      _selectedPackSize = widget.product.defaultPackSizeOption;
    }
  }

  List<NaturalPackSizeOption> get _availablePackSizes =>
      widget.product.effectivePackSizes.where((s) => s.isAvailable).toList();

  double get _activePrice => _selectedPackSize?.price ?? widget.product.price;

  String get _activePackLabel =>
      _selectedPackSize?.label ?? widget.product.defaultPackSizeLabel;

  void _openDetail() {
    final p = widget.product;
    final selected = _selectedPackSize;
    final detailProduct = selected == null
        ? p
        : p.copyWith(
            packSizes: p.effectivePackSizes
                .map(
                  (opt) => NaturalPackSizeOption(
                    id: opt.id,
                    label: opt.label,
                    quantityValue: opt.quantityValue,
                    unit: opt.unit,
                    normalizedAmount: opt.normalizedAmount,
                    price: opt.price,
                    isAvailable: opt.isAvailable,
                    isDefault: opt.id == selected.id,
                  ),
                )
                .toList(),
          );
    widget.onOpenDetail(detailProduct);
  }

  void _handleAdd() {
    final opt = _selectedPackSize;
    final productToAdd = opt != null
        ? widget.product.copyWith(
            id: '${widget.product.id}-${opt.id}',
            price: opt.price,
            portion: opt.label,
            totalWeightGrams: opt.normalizedAmount,
          )
        : widget.product;
    widget.onAddToCart(productToAdd, 1);
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final p = widget.product;
    final shortDesc = p.effectiveShortDescription;
    final availableSizes = _availablePackSizes;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: _openDetail,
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
                    .withValues(alpha: _hovered ? 0.09 : 0.04),
                blurRadius: _hovered ? 26 : 12,
                offset: Offset(0, _hovered ? 10 : 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Clean Warm Studio Image Canvas (Complements Hot Picks full-bleed photos)
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Container(
                  color: const Color(0xFFFBF9FE),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedScale(
                        scale: (disableMotion || !_hovered) ? 1.0 : 1.04,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        child: SaladovaImage.asset(
                          p.imagePath,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            p.effectiveBrand.toUpperCase(),
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: AppColors.brandPurple,
                            ),
                          ),
                        ),
                      ),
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
              ),

              // 2. Content Hierarchy: Name -> Short Description -> Pack Size -> Price & Actions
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
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      if (shortDesc.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          shortDesc,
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

                      // Interactive Pack Size Selector
                      _buildPackSelector(availableSizes),
                      const Spacer(),
                      const SizedBox(height: 16),
                      const Divider(height: 1, color: AppColors.borderSubtle),
                      const SizedBox(height: 14),

                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            '₹${_activePrice.toStringAsFixed(0)}',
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
                            onPressed: _openDetail,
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
                            onPressed: _handleAdd,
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

  Widget _buildPackSelector(List<NaturalPackSizeOption> availableSizes) {
    final activeLabel = _activePackLabel;
    if (availableSizes.length <= 1) {
      if (activeLabel.isEmpty) return const SizedBox.shrink();
      return _packBadge(activeLabel, interactive: false);
    }

    return PopupMenuButton<NaturalPackSizeOption>(
      tooltip: 'Select Pack Size',
      onSelected: (option) => setState(() => _selectedPackSize = option),
      offset: const Offset(0, 34),
      elevation: 6,
      color: AppColors.pureWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      itemBuilder: (context) => availableSizes.map((option) {
        final isSelected = _selectedPackSize?.id == option.id;
        return PopupMenuItem<NaturalPackSizeOption>(
          value: option,
          height: 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                option.label,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.brandPurple
                      : AppColors.darkCharcoal,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                '₹${option.price.toStringAsFixed(0)}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected
                      ? AppColors.brandPurple
                      : AppColors.textMuted,
                ),
              ),
            ],
          ),
        );
      }).toList(),
      child: _packBadge(activeLabel, interactive: true),
    );
  }

  Widget _packBadge(String label, {required bool interactive}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: interactive
            ? const Color(0xFFF4EFFA)
            : const Color(0xFFF8F7FA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: interactive ? AppColors.selectedBorder : AppColors.borderSubtle,
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 13,
            color: AppColors.brandPurple,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.brandPurple,
            ),
          ),
          if (interactive) ...[
            const SizedBox(width: 3),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: AppColors.brandPurple,
            ),
          ],
        ],
      ),
    );
  }
}
