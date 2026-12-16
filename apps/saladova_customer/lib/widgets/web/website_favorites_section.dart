import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/website_section_config.dart';

/// Full-screen Website-only "Choose Your Favorites" category showcase.
/// Four pure circular category images in a centered row + single refined shared brand statement underneath.
class WebsiteFavoritesSection extends StatelessWidget {
  final WebsiteFavoritesSectionConfig config;
  final bool hasLiveSync;
  final ValueChanged<String> onSelectFreshFoodCategory;
  final VoidCallback onSelectByos;

  const WebsiteFavoritesSection({
    super.key,
    this.config = WebsiteFavoritesSectionConfig.defaults,
    this.hasLiveSync = false,
    required this.onSelectFreshFoodCategory,
    required this.onSelectByos,
  });

  void _handleCategoryTap(WebsiteFavoriteCategoryItemConfig item) {
    final codeUpper = item.code.trim().toUpperCase();
    if (item.destination == WebsiteFavoriteDestination.buildYourOwnSalad ||
        codeUpper == 'BYOS' ||
        codeUpper == 'BUILD_YOUR_OWN_SALAD') {
      onSelectByos();
      return;
    }
    if (codeUpper.isNotEmpty) {
      onSelectFreshFoodCategory(codeUpper);
      return;
    }
    switch (item.destination) {
      case WebsiteFavoriteDestination.freshFoodSalads:
        onSelectFreshFoodCategory('SALADS');
        break;
      case WebsiteFavoriteDestination.freshFoodBeverages:
        onSelectFreshFoodCategory('BEVERAGES');
        break;
      case WebsiteFavoriteDestination.freshFoodSandwiches:
        onSelectFreshFoodCategory('SANDWICHES');
        break;
      case WebsiteFavoriteDestination.freshFoodCategory:
        onSelectFreshFoodCategory('SALADS');
        break;
      case WebsiteFavoriteDestination.buildYourOwnSalad:
        onSelectByos();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!config.isVisible) return const SizedBox.shrink();

    final visibleItems = config.categories.where((c) => c.isVisible).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    if (visibleItems.isEmpty && hasLiveSync) {
      return const SizedBox.shrink();
    }
    final items = visibleItems.isNotEmpty
        ? visibleItems
        : WebsiteFavoritesSectionConfig.defaults.categories;

    final media = MediaQuery.of(context);
    final width = media.size.width;
    final availableViewportHeight =
        math.max(580.0, media.size.height - media.padding.top - 72.0);
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;

    // Clamp-based responsive Poppins typography scaling cleanly across Desktop, Laptop, Tablet, Mobile Web
    final eyebrowSize = (width * 0.0115).clamp(12.5, 16.5);
    final headingSize = (width * 0.048).clamp(34.0, 70.0);
    final labelSize = (width * 0.0145).clamp(15.0, 20.0);
    final statementSize = (width * 0.0175).clamp(16.0, 23.0);

    final horizontalPad = isDesktop ? 64.0 : (isTablet ? 36.0 : 20.0);
    final verticalPad = isDesktop ? 64.0 : (isTablet ? 52.0 : 44.0);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: availableViewportHeight),
      child: Container(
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
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Centered dominant section heading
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
                    letterSpacing: -1.4,
                    height: 1.0,
                    color: AppColors.brandPurple,
                  ),
                ),
                SizedBox(height: isDesktop ? 56 : (isTablet ? 44 : 36)),

                // 2. Centered circular category row (desktop/laptop) or 2x2 circular grid (tablet/mobile)
                if (width >= 900)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const SizedBox(width: 32),
                        Expanded(
                          child: _CircularFavoriteItem(
                            item: items[i],
                            labelSize: labelSize,
                            onTap: () => _handleCategoryTap(items[i]),
                          ),
                        ),
                      ],
                    ],
                  )
                else
                  _buildResponsiveGrid(items, labelSize, isTablet),

                // Comfortable vertical separation from category names
                SizedBox(height: isDesktop ? 74 : (isTablet ? 56 : 44)),

                // 3. Single refined shared brand statement (light weight, ONLY "EVERY DAY" highlighted in coral)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Text.rich(
                    TextSpan(
                      text: config.sharedHeadlinePrefix,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: statementSize,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 1.4,
                        height: 1.4,
                        color: AppColors.darkCharcoal,
                      ),
                      children: [
                        TextSpan(
                          text: config.sharedHeadlineHighlight,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: statementSize,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                            height: 1.4,
                            color: AppColors.coral,
                          ),
                        ),
                        if (config.sharedHeadlineSuffix.isNotEmpty)
                          TextSpan(
                            text: config.sharedHeadlineSuffix,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: statementSize,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 1.4,
                              height: 1.4,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResponsiveGrid(
    List<WebsiteFavoriteCategoryItemConfig> items,
    double labelSize,
    bool isTablet,
  ) {
    final rows = <List<WebsiteFavoriteCategoryItemConfig>>[];
    for (var i = 0; i < items.length; i += 2) {
      rows.add(items.sublist(i, math.min(i + 2, items.length)));
    }
    final colGap = isTablet ? 32.0 : 20.0;
    final rowGap = isTablet ? 36.0 : 28.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) SizedBox(height: rowGap),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CircularFavoriteItem(
                  item: rows[r][0],
                  labelSize: labelSize,
                  onTap: () => _handleCategoryTap(rows[r][0]),
                ),
              ),
              SizedBox(width: colGap),
              if (rows[r].length > 1)
                Expanded(
                  child: _CircularFavoriteItem(
                    item: rows[r][1],
                    labelSize: labelSize,
                    onTap: () => _handleCategoryTap(rows[r][1]),
                  ),
                )
              else
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ],
      ],
    );
  }
}

class _CircularFavoriteItem extends StatefulWidget {
  final WebsiteFavoriteCategoryItemConfig item;
  final double labelSize;
  final VoidCallback onTap;

  const _CircularFavoriteItem({
    required this.item,
    required this.labelSize,
    required this.onTap,
  });

  @override
  State<_CircularFavoriteItem> createState() => _CircularFavoriteItemState();
}

class _CircularFavoriteItemState extends State<_CircularFavoriteItem> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final targetScale = disableMotion
        ? 1.0
        : (_pressed ? 0.97 : (_hovered ? 1.04 : 1.0));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: targetScale,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: AspectRatio(
                aspectRatio: 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.pureWhite,
                    border: Border.all(
                      color: _hovered
                          ? AppColors.brandPurple.withValues(alpha: 0.35)
                          : AppColors.borderSubtle,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: _hovered ? 0.13 : 0.07),
                        blurRadius: _hovered ? 26 : 16,
                        offset: Offset(0, _hovered ? 10 : 6),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(4),
                  child: ClipOval(
                    child: SaladovaImage(
                      path: widget.item.imagePath,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.item.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: widget.labelSize,
                fontWeight: FontWeight.w600,
                height: 1.25,
                letterSpacing: -0.2,
                color: AppColors.darkCharcoal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
