import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/catalog_item.dart';
import '../../services/website_app_store.dart';
import '../../widgets/hot_picks_product_card.dart';
import '../../widgets/web/website_page_shell.dart';

/// Dedicated Website Category Page supporting:
/// `/salads`, `/beverages`, `/sandwiches`, `/natural-products`,
/// `/natural-products/vinegar`, `/natural-products/spices`,
/// `/natural-products/sauce`, `/natural-products/oil`.
class WebsiteCategoryPage extends StatefulWidget {
  final String categoryCode;
  final String routeName;

  const WebsiteCategoryPage({
    super.key,
    required this.categoryCode,
    required this.routeName,
  });

  @override
  State<WebsiteCategoryPage> createState() => _WebsiteCategoryPageState();
}

class _WebsiteCategoryPageState extends State<WebsiteCategoryPage> {
  final TextEditingController _searchController = TextEditingController();
  String _dietFilter = 'ALL'; // ALL | VEG | HIGH_PROTEIN
  String _sortOption = 'RELEVANCE'; // RELEVANCE | PRICE_ASC | PRICE_DESC

  bool _isNaturalSectionFor(WebsiteAppStore store) =>
      store.isNaturalCategoryCode(widget.categoryCode);

  bool get _isNaturalSection =>
      WebsiteAppStore.instance.isNaturalCategoryCode(widget.categoryCode);

  @override
  void initState() {
    super.initState();
    final store = WebsiteAppStore.instance;
    if (!store.catalogLoadedFromApi && !store.isLoadingCatalog) {
      store.refreshCatalogIfStale();
    }
  }

  @override
  void didUpdateWidget(covariant WebsiteCategoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryCode != widget.categoryCode ||
        oldWidget.routeName != widget.routeName) {
      _searchController.clear();
      _dietFilter = 'ALL';
      _sortOption = 'RELEVANCE';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CatalogProduct> _filterProducts(WebsiteAppStore store) {
    if (!store.catalogLoadedFromApi) {
      return const [];
    }
    final resolvedCat = store.resolveCategory(widget.categoryCode);
    final code = (resolvedCat?.code ?? widget.categoryCode).toUpperCase();
    final rawCode = widget.categoryCode.toUpperCase();
    final isNat = _isNaturalSectionFor(store) ||
        (resolvedCat?.division == 'NATURAL_PRODUCTS');
    final baseList = isNat
        ? store.products.where((p) =>
            p.isNaturalProduct ||
            store.isNaturalCategoryCode(p.category)).toList()
        : store.products;

    Iterable<CatalogProduct> filtered = baseList.where((p) {
      final pCat = p.category.toUpperCase();
      final pNat = (p.naturalCategory ?? '').toUpperCase();
      switch (code) {
        case 'SALADS':
          return !p.isNaturalProduct &&
              (pCat == 'SALADS' ||
                  pCat == 'READY_SALADS' ||
                  pCat == 'HEALTHY_BOWLS');
        case 'BEVERAGES':
          return pCat == 'BEVERAGES';
        case 'SANDWICHES':
          return pCat == 'SANDWICHES';
        case 'NATURAL_ALL':
          return p.isNaturalProduct || store.isNaturalCategoryCode(p.category);
        case 'VINEGAR':
          return p.isNaturalProduct &&
              (pCat == 'VINEGAR' ||
                  pNat == 'VINEGARS' ||
                  p.name.toLowerCase().contains('vinegar'));
        case 'SPICES':
          return p.isNaturalProduct &&
              (pCat == 'SPICES' ||
                  pCat == 'SPICES_ROOTS' ||
                  pNat == 'SPICES' ||
                  p.name.toLowerCase().contains('sugar') ||
                  p.name.toLowerCase().contains('spice'));
        case 'SAUCE':
          return p.isNaturalProduct &&
              (pCat == 'SAUCE' ||
                  pNat == 'SAUCE' ||
                  p.name.toLowerCase().contains('sauce'));
        case 'OIL':
          return p.isNaturalProduct &&
              (pCat == 'OIL' ||
                  pNat == 'OILS' ||
                  p.name.toLowerCase().contains('oil'));
        default:
          return pCat == code ||
              pCat == rawCode ||
              pNat == code ||
              pNat == rawCode ||
              pNat == '${code}S' ||
              '${pNat}S' == code;
      }
    });

    if (!isNat) {
      if (_dietFilter == 'VEG') {
        filtered = filtered.where((p) => p.isVeg);
      } else if (_dietFilter == 'HIGH_PROTEIN') {
        filtered = filtered.where((p) => p.isHighProtein || p.protein >= 25.0);
      }
    }

    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((p) =>
          p.name.toLowerCase().contains(query) ||
          p.description.toLowerCase().contains(query) ||
          p.effectiveShortDescription.toLowerCase().contains(query));
    }

    final result = filtered.toList();
    if (_sortOption == 'PRICE_ASC') {
      result.sort((a, b) => a.price.compareTo(b.price));
    } else if (_sortOption == 'PRICE_DESC') {
      result.sort((a, b) => b.price.compareTo(a.price));
    }
    return result;
  }

  (String eyebrow, String title, String description) _resolveHeading(
    WebsiteAppStore store,
  ) {
    final resolvedCat = store.resolveCategory(widget.categoryCode);
    final code = (resolvedCat?.code ?? widget.categoryCode).toUpperCase();
    final catDesc = resolvedCat?.description;

    switch (code) {
      case 'SALADS':
        return (
          'FRESH TO ORDER',
          'SALADS & NUTRIENT BOWLS',
          catDesc ?? 'Crisp hydroponic greens, superfoods, and protein-balanced chef bowls.',
        );
      case 'BEVERAGES':
        return (
          'COLD-PRESSED ELIXIRS',
          'BEVERAGES',
          catDesc ?? 'Refreshing cold-pressed greens and raw prebiotic herbal tonics.',
        );
      case 'SANDWICHES':
        return (
          'ARTISANAL BAKERY',
          'ARTISANAL SANDWICHES',
          catDesc ?? 'Wholesome multigrain & sourdough sandwiches layered with clean ingredients.',
        );
      case 'VINEGAR':
        return (
          'SPICES ROOTS • LIVING CULTURES',
          'NATURAL VINEGARS',
          catDesc ?? 'Small-batch raw coconut and artisanal vinegars fermented with the Mother.',
        );
      case 'SPICES':
        return (
          'SPICES ROOTS • SINGLE-ORIGIN',
          'NATURAL SPICES & SUGARS',
          catDesc ?? 'Unrefined low-GI coconut blossom sugar and aromatic whole spice blends.',
        );
      case 'SAUCE':
        return (
          'SPICES ROOTS • HANDCRAFTED',
          'NATURAL SAUCES',
          catDesc ?? 'Artisanal savory sauces crafted without artificial preservatives.',
        );
      case 'OIL':
        return (
          'SPICES ROOTS • COLD-PRESSED',
          'COLD-PRESSED NATURAL OILS',
          catDesc ?? 'Pure unrefined cooking oils pressed cold in small batches.',
        );
      case 'NATURAL_ALL':
        return (
          'PURE & ARTISANAL PANTRY',
          'NATURAL PRODUCTS',
          'Explore single-origin living vinegars, raw spices, artisanal sauces, and cold-pressed oils.',
        );
      default:
        if (resolvedCat != null) {
          return (
            resolvedCat.division == 'NATURAL_PRODUCTS'
                ? 'SPICES ROOTS • ARTISANAL PANTRY'
                : 'FRESH TO ORDER',
            resolvedCat.name.toUpperCase(),
            catDesc ?? 'Explore curated SALADOVA ${resolvedCat.name} offerings.',
          );
        }
        return (
          'PURE & ARTISANAL PANTRY',
          'NATURAL PRODUCTS',
          'Explore single-origin living vinegars, raw spices, artisanal sauces, and cold-pressed oils.',
        );
    }
  }

  void _openProductPage(BuildContext context, CatalogProduct product) {
    final slug = WebsiteAppStore.productSlugFor(product);
    Navigator.of(context).pushNamed('/products/$slug');
  }

  Future<void> _handleSaveToggle(BuildContext context, CatalogProduct product) async {
    final store = WebsiteAppStore.instance;
    if (!store.isAuthenticated) {
      Navigator.of(context).pushNamed('/login?redirect=${Uri.encodeComponent(widget.routeName)}');
      return;
    }
    await store.toggleSavedProduct(product);
  }

  void _handleQuickAdd(BuildContext context, CatalogProduct product) {
    final store = WebsiteAppStore.instance;
    final selectedProduct = product.isNaturalProduct && product.defaultPackSizeOption != null
        ? product.copyWith(
            id: '${product.id}-${product.defaultPackSizeOption!.id}',
            price: product.defaultPackSizeOption!.price,
            portion: product.defaultPackSizeOption!.label,
            totalWeightGrams: product.defaultPackSizeOption!.normalizedAmount,
          )
        : product;
    store.addProductToCart(selectedProduct, 1);
  }

  @override
  Widget build(BuildContext context) {
    final store = WebsiteAppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final (eyebrow, title, description) = _resolveHeading(store);
        final items = _filterProducts(store);
        final width = MediaQuery.sizeOf(ctx).width;
        final isDesktop = width >= 1024;
        final isTablet = width >= 640 && width < 1024;
        final horizontalPad = isDesktop ? 64.0 : (isTablet ? 32.0 : 20.0);

        final columns = width >= 1180
            ? 4
            : (width >= 860 ? 3 : (width >= 560 ? 2 : 1));

        return WebsitePageShell(
          breadcrumbs: [
            if (_isNaturalSection && widget.routeName != '/natural-products')
              const WebsiteBreadcrumbItem(
                label: 'Natural Products',
                route: '/natural-products',
              ),
            WebsiteBreadcrumbItem(
              label: store.categoryLabelForRoute(widget.routeName),
            ),
          ],
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: isDesktop ? 48 : 32,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Editorial Page Header
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          eyebrow,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.2,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: (width * 0.036).clamp(28.0, 48.0),
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.0,
                            height: 1.08,
                            color: AppColors.brandPurple,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Text(
                            description,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 15.5,
                              height: 1.55,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),

                    // 2. Category Switch Tabs & Filters Bar
                    Wrap(
                      spacing: 10,
                      runSpacing: 12,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _isNaturalSectionFor(store)
                              ? [
                                  _NavTabPill(
                                    label: 'All Natural',
                                    selected:
                                        widget.categoryCode == 'NATURAL_ALL',
                                    onTap: () => Navigator.of(ctx)
                                        .pushReplacementNamed(
                                            '/natural-products'),
                                  ),
                                  ...(store.pantryCategories.isNotEmpty
                                      ? store.pantryCategories.map((cat) {
                                          final cCode =
                                              cat.code.trim().toUpperCase();
                                          final route = switch (cCode) {
                                            'VINEGAR' =>
                                              '/natural-products/vinegar',
                                            'SPICES' =>
                                              '/natural-products/spices',
                                            'SAUCE' =>
                                              '/natural-products/sauce',
                                            'OIL' => '/natural-products/oil',
                                            _ =>
                                              '/natural-products/${Uri.encodeComponent(cCode.toLowerCase())}',
                                          };
                                          return _NavTabPill(
                                            label: cat.name,
                                            selected: widget.categoryCode
                                                    .toUpperCase() ==
                                                cCode,
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(route),
                                          );
                                        }).toList()
                                      : [
                                          _NavTabPill(
                                            label: 'Natural Vinegar',
                                            selected:
                                                widget.categoryCode == 'VINEGAR',
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(
                                                    '/natural-products/vinegar'),
                                          ),
                                          _NavTabPill(
                                            label: 'Natural Spices',
                                            selected:
                                                widget.categoryCode == 'SPICES',
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(
                                                    '/natural-products/spices'),
                                          ),
                                          _NavTabPill(
                                            label: 'Natural Sauce',
                                            selected:
                                                widget.categoryCode == 'SAUCE',
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(
                                                    '/natural-products/sauce'),
                                          ),
                                          _NavTabPill(
                                            label: 'Natural Oil',
                                            selected:
                                                widget.categoryCode == 'OIL',
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(
                                                    '/natural-products/oil'),
                                          ),
                                        ]),
                                ]
                              : [
                                  ...(store.freshCategories.isNotEmpty
                                      ? store.freshCategories.map((cat) {
                                          final cCode =
                                              cat.code.trim().toUpperCase();
                                          final route = switch (cCode) {
                                            'SALADS' => '/salads',
                                            'BEVERAGES' => '/beverages',
                                            'SANDWICHES' => '/sandwiches',
                                            _ =>
                                              '/catalog/${Uri.encodeComponent(cCode.toLowerCase())}',
                                          };
                                          return _NavTabPill(
                                            label: cat.name,
                                            selected: widget.categoryCode
                                                    .toUpperCase() ==
                                                cCode,
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(route),
                                          );
                                        }).toList()
                                      : [
                                          _NavTabPill(
                                            label: 'Salads',
                                            selected:
                                                widget.categoryCode == 'SALADS',
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed('/salads'),
                                          ),
                                          _NavTabPill(
                                            label: 'Beverages',
                                            selected: widget.categoryCode ==
                                                'BEVERAGES',
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(
                                                    '/beverages'),
                                          ),
                                          _NavTabPill(
                                            label: 'Artisanal Sandwiches',
                                            selected: widget.categoryCode ==
                                                'SANDWICHES',
                                            onTap: () => Navigator.of(ctx)
                                                .pushReplacementNamed(
                                                    '/sandwiches'),
                                          ),
                                        ]),
                                  _NavTabPill(
                                    label: 'Build Your Own Salad →',
                                    selected: false,
                                    accent: true,
                                    onTap: () => Navigator.of(ctx)
                                        .pushNamed('/build-your-own-salad'),
                                  ),
                                ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: isDesktop ? 240 : 180,
                              height: 42,
                              child: TextField(
                                controller: _searchController,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13.5,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Search products...',
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    size: 18,
                                    color: AppColors.textMuted,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  filled: true,
                                  fillColor: const Color(0xFFFAF9FC),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: AppColors.borderSubtle),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: AppColors.brandPurple),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              height: 42,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite,
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: AppColors.borderSubtle),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _sortOption,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.darkCharcoal,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'RELEVANCE',
                                        child: Text('Featured')),
                                    DropdownMenuItem(
                                        value: 'PRICE_ASC',
                                        child: Text('Price: Low to High')),
                                    DropdownMenuItem(
                                        value: 'PRICE_DESC',
                                        child: Text('Price: High to Low')),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _sortOption = v);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    if (!_isNaturalSection) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final (key, label) in const [
                            ('ALL', 'All Choices'),
                            ('VEG', '100% Vegetarian'),
                            ('HIGH_PROTEIN', 'High Protein (25g+)'),
                          ])
                            ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  fontWeight: _dietFilter == key
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: _dietFilter == key
                                      ? AppColors.brandPurple
                                      : AppColors.textMuted,
                                ),
                              ),
                              selected: _dietFilter == key,
                              selectedColor: AppColors.lavenderLight,
                              backgroundColor: AppColors.pureWhite,
                              side: BorderSide(
                                color: _dietFilter == key
                                    ? AppColors.selectedBorder
                                    : AppColors.borderSubtle,
                              ),
                              onSelected: (_) =>
                                  setState(() => _dietFilter = key),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 32),

                    // 3. Loading / Error / Empty / Responsive Grid
                    if (!store.catalogLoadedFromApi &&
                        (store.isLoadingCatalog || store.catalogError == null))
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 80),
                        child: Center(
                          child: CircularProgressIndicator(
                              color: AppColors.brandPurple),
                        ),
                      )
                    else if (store.catalogError != null &&
                        !store.catalogLoadedFromApi)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 56),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAF8FC),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Center(
                          child: Column(
                            children: [
                              Text(
                                store.catalogError!,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.darkCharcoal,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: () => store.refreshCatalogIfStale(force: true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandPurple,
                                  foregroundColor: AppColors.pureWhite,
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (items.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 56),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAF8FC),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.inventory_2_outlined,
                              size: 42,
                              color: AppColors.brandPurple,
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'No Products Found',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkCharcoal,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Try adjusting your search or filter selections, or explore all SALADOVA offerings.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _dietFilter = 'ALL');
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.coral,
                                foregroundColor: AppColors.pureWhite,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24, vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Reset Filters',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      _buildGrid(
                        context: ctx,
                        items: items,
                        columns: columns,
                        isDesktop: isDesktop,
                        store: store,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGrid({
    required BuildContext context,
    required List<CatalogProduct> items,
    required int columns,
    required bool isDesktop,
    required WebsiteAppStore store,
  }) {
    final rows = <List<CatalogProduct>>[];
    for (var i = 0; i < items.length; i += columns) {
      rows.add(items.sublist(i, math.min(i + columns, items.length)));
    }
    final colGap = isDesktop ? 26.0 : 18.0;
    final rowGap = isDesktop ? 28.0 : 20.0;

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
                      child: _CategoryProductCard(
                        product: rows[r][c],
                        isSaved: store.isProductSaved(rows[r][c]),
                        onToggleSave: () =>
                            _handleSaveToggle(context, rows[r][c]),
                        onOpenProduct: () =>
                            _openProductPage(context, rows[r][c]),
                        onQuickAdd: () =>
                            _handleQuickAdd(context, rows[r][c]),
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

class _NavTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool accent;
  final VoidCallback onTap;

  const _NavTabPill({
    required this.label,
    required this.selected,
    this.accent = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.brandPurple
          : (accent ? AppColors.coralLight : AppColors.pureWhite),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected
                  ? AppColors.brandPurple
                  : (accent
                      ? AppColors.coral.withValues(alpha: 0.45)
                      : AppColors.borderSubtle),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13.5,
              fontWeight: selected || accent ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? AppColors.pureWhite
                  : (accent ? AppColors.coralDark : AppColors.darkCharcoal),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryProductCard extends StatefulWidget {
  final CatalogProduct product;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onOpenProduct;
  final VoidCallback onQuickAdd;

  const _CategoryProductCard({
    required this.product,
    required this.isSaved,
    required this.onToggleSave,
    required this.onOpenProduct,
    required this.onQuickAdd,
  });

  @override
  State<_CategoryProductCard> createState() => _CategoryProductCardState();
}

class _CategoryProductCardState extends State<_CategoryProductCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final activePrice = p.isNaturalProduct && p.defaultPackSizeOption != null
        ? p.defaultPackSizeOption!.price
        : p.price;
    final subtitleText = p.isNaturalProduct
        ? p.effectiveShortDescription
        : p.description;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onOpenProduct,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _hovered
                  ? AppColors.selectedBorder
                  : AppColors.borderSubtle,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF272139)
                    .withValues(alpha: _hovered ? 0.10 : 0.045),
                blurRadius: _hovered ? 26 : 12,
                offset: Offset(0, _hovered ? 10 : 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: (disableMotion || !_hovered) ? 1.0 : 1.04,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      child: SaladovaImage.asset(p.imagePath, fit: BoxFit.cover),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          p.isNaturalProduct
                              ? p.effectiveBrand.toUpperCase()
                              : (p.isVeg ? 'VEG • ${p.tag}' : p.tag),
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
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
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!p.isNaturalProduct) ...[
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
                      ],
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      if (subtitleText.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitleText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            height: 1.4,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (p.isNaturalProduct)
                        Text(
                          'Pack: ${p.defaultPackSizeLabel}',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.brandPurple,
                          ),
                        )
                      else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 7, horizontal: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8F7FA),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: const Color(0xFFECE8F2), width: 0.8),
                          ),
                          child: Row(
                            children: [
                              _CatalogMacroCell(
                                  label: 'CAL', value: '${p.calories}'),
                              const _CatalogMacroDivider(),
                              _CatalogMacroCell(
                                  label: 'PROT',
                                  value: '${p.protein.toStringAsFixed(0)}g'),
                              const _CatalogMacroDivider(),
                              _CatalogMacroCell(
                                  label: 'CARB',
                                  value: '${p.carbs.toStringAsFixed(0)}g'),
                              const _CatalogMacroDivider(),
                              _CatalogMacroCell(
                                  label: 'FAT',
                                  value: '${p.fats.toStringAsFixed(0)}g'),
                              const _CatalogMacroDivider(),
                              _CatalogMacroCell(
                                  label: 'FIBRE',
                                  value: '${p.fibre.toStringAsFixed(0)}g'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: () =>
                              HotPicksProductCard.showIngredientBreakdownSheet(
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
                      ],
                      const Spacer(),
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: AppColors.borderSubtle),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '₹${activePrice.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.darkCharcoal,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: widget.onOpenProduct,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: const Size(44, 36),
                            ),
                            child: const Text(
                              'View',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.brandPurple,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          ElevatedButton.icon(
                            onPressed: widget.onQuickAdd,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.coral,
                              foregroundColor: AppColors.pureWhite,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              minimumSize: const Size(76, 38),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text(
                              'Add',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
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

class _CatalogMacroCell extends StatelessWidget {
  final String label;
  final String value;

  const _CatalogMacroCell({required this.label, required this.value});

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

class _CatalogMacroDivider extends StatelessWidget {
  const _CatalogMacroDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 18,
      color: const Color(0xFFE6E1EE),
    );
  }
}
