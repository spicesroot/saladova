import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../models/cart_item.dart';
import '../../services/byos_remote_loader.dart';
import '../../services/website_app_store.dart';
import '../../widgets/web/website_page_shell.dart';
import '../byos_stepper_sheet.dart';

class _ByosWebCategory {
  final String key;
  final String label;
  final String description;
  final String thumbImage;
  final bool isMandatory;
  final int minSelections;
  final int maxSelections;

  const _ByosWebCategory({
    required this.key,
    required this.label,
    required this.description,
    required this.thumbImage,
    this.isMandatory = false,
    this.minSelections = 0,
    required this.maxSelections,
  });
}

/// Image-led Website Custom Salad Studio (`/build-your-own-salad`).
/// Preserves all existing BYOS categories, ingredient images, gram weights,
/// macros, max-selection caps, pricing rules (Base ₹249 + extras), and CartItem integration.
class WebsiteByosPage extends StatefulWidget {
  const WebsiteByosPage({super.key});

  @override
  State<WebsiteByosPage> createState() => _WebsiteByosPageState();
}

class _WebsiteByosPageState extends State<WebsiteByosPage> {
  double _baseSaladPrice = 249.0;

  String _selectedCategoryFilter = 'ALL'; // 'ALL' or category key
  String _saladName = 'My Custom Salad';
  bool _editingName = false;
  int _bowlQuantity = 1;
  late final TextEditingController _nameController;

  // Dynamic backend-driven selections, categories, and ingredients
  final Map<String, int> _quantities = {};

  List<_ByosWebCategory> _categories = const [];
  List<ByosIngredientOption> _ingredients = const [];
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _saladName);
    _loadRemoteByosConfig();
  }

  void _applyRemoteConfig(ByosRemoteConfigData remote) {
    final nextCats = remote.categories
        .map(
          (c) => _ByosWebCategory(
            key: c.key,
            label: c.label,
            description: c.description,
            thumbImage: c.thumbImage,
            isMandatory: c.isMandatory,
            minSelections: c.minSelections,
            maxSelections: c.maxSelections,
          ),
        )
        .toList();
    final nextIngs = remote.ingredients
        .map(
          (i) => ByosIngredientOption(
            id: i.id,
            name: i.name,
            categoryKey: i.categoryKey,
            grams: i.grams,
            extraPrice: i.extraPrice,
            calories: i.calories,
            protein: i.protein,
            carbs: i.carbs,
            fats: i.fats,
            fibre: i.fibre,
            isInStock: i.isInStock,
            maxPortions: i.maxPortions,
            imagePath: i.imagePath,
          ),
        )
        .toList();
    _baseSaladPrice = remote.baseSaladPrice;
    _categories = nextCats;
    _ingredients = nextIngs;
    if (_quantities.isEmpty) {
      for (final cat in _categories) {
        if (cat.isMandatory || cat.minSelections > 0) {
          final avail = _ingredients.where(
            (i) => i.categoryKey == cat.key && i.isInStock,
          );
          if (avail.isNotEmpty) {
            _quantities[avail.first.id] = 1;
          }
        }
      }
    }
  }

  Future<void> _loadRemoteByosConfig() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final remote = await ByosRemoteLoader.load();
      if (!mounted) return;
      setState(() {
        _applyRemoteConfig(remote);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Unable to load ingredients. Please try again.';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  int _categoryCount(String catKey) {
    int count = 0;
    for (final opt in _ingredients) {
      if (opt.categoryKey == catKey) count += _quantities[opt.id] ?? 0;
    }
    return count;
  }

  int get _totalSelectedCount =>
      _quantities.values.fold<int>(0, (sum, q) => sum + q);

  double get _extrasTotal {
    double extras = 0;
    for (final opt in _ingredients) {
      final qty = _quantities[opt.id] ?? 0;
      if (qty > 0) extras += opt.extraPrice * qty;
    }
    return extras;
  }

  double get _unitPrice =>
      _totalSelectedCount == 0 ? 0.0 : (_baseSaladPrice + _extrasTotal);

  double get _finalTotal => _unitPrice * _bowlQuantity;

  int get _totalCalories => _ingredients.fold<int>(
      0, (s, o) => s + o.calories * (_quantities[o.id] ?? 0));

  double get _totalProtein => _ingredients.fold<double>(
      0, (s, o) => s + o.protein * (_quantities[o.id] ?? 0));

  double get _totalCarbs => _ingredients.fold<double>(
      0, (s, o) => s + o.carbs * (_quantities[o.id] ?? 0));

  double get _totalFats => _ingredients.fold<double>(
      0, (s, o) => s + o.fats * (_quantities[o.id] ?? 0));

  double get _totalFibre => _ingredients.fold<double>(
      0, (s, o) => s + o.fibre * (_quantities[o.id] ?? 0));

  int get _totalGrams => _ingredients.fold<int>(
      0, (s, o) => s + o.grams * (_quantities[o.id] ?? 0));

  List<ByosIngredientOption> get _selectedList =>
      _ingredients.where((o) => (_quantities[o.id] ?? 0) > 0).toList();

  void _updateQuantity(ByosIngredientOption opt, int nextQty) {
    final catMeta = _categories.firstWhere((c) => c.key == opt.categoryKey);
    final currentOptQty = _quantities[opt.id] ?? 0;
    final currentCatCount = _categoryCount(opt.categoryKey);

    if (nextQty > currentOptQty && !opt.isInStock) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.darkCharcoal,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text('${opt.name} is currently out of stock.'),
          ),
        );
      return;
    }

    if (nextQty > currentOptQty && nextQty > opt.maxPortions) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.darkCharcoal,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text('Maximum ${opt.maxPortions} portions allowed for ${opt.name}.'),
          ),
        );
      return;
    }

    if (nextQty > currentOptQty && currentCatCount >= catMeta.maxSelections) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.darkCharcoal,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(
              'Maximum ${catMeta.maxSelections} selections allowed in ${catMeta.label}.',
            ),
          ),
        );
      return;
    }

    setState(() {
      if (nextQty <= 0) {
        _quantities.remove(opt.id);
      } else {
        _quantities[opt.id] = nextQty;
      }
    });
  }

  void _addToCart() {
    if (_totalSelectedCount == 0) return;

    for (final cat in _categories) {
      final count = _categoryCount(cat.key);
      final minRequired = cat.isMandatory
          ? (cat.minSelections > 0 ? cat.minSelections : 1)
          : cat.minSelections;
      if (minRequired > 0 && count < minRequired) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AppColors.darkCharcoal,
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Please select at least $minRequired option(s) in ${cat.label}.',
              ),
            ),
          );
        return;
      }
    }

    final selectionsList = _quantities.entries
        .where((e) => e.value > 0)
        .map((e) => {'ingredientId': e.key, 'portions': e.value})
        .toList();

    final namesSummary = _selectedList.map((o) {
      final qty = _quantities[o.id] ?? 1;
      return qty > 1 ? '$qty× ${o.name}' : o.name;
    }).join(', ');

    final customItem = CartItem(
      id: 'byos-${DateTime.now().millisecondsSinceEpoch}',
      name: _saladName,
      price: _unitPrice,
      quantity: _bowlQuantity,
      image: 'assets/images/products/salad_byos_custom_studio.png',
      tag: 'CUSTOM BYOS • $_totalCalories KCAL',
      subtitle:
          '$_totalGrams g • ${_totalProtein.toStringAsFixed(0)}g protein • $namesSummary',
      basePrice: _baseSaladPrice,
      extraPrice: _unitPrice - _baseSaladPrice,
      isByos: true,
      byosSummary: {
        'type': 'BYOS',
        'saladName': _saladName,
        'baseSaladPrice': _baseSaladPrice,
        'calories': _totalCalories,
        'protein': _totalProtein,
        'carbs': _totalCarbs,
        'fats': _totalFats,
        'fibre': _totalFibre,
        'selections': selectionsList,
      },
    );

    WebsiteAppStore.instance.addCustomCartItem(customItem);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 640 && width < 1024;
    final horizontalPad = isDesktop ? 64.0 : (isTablet ? 32.0 : 20.0);

    final activeCategories = _selectedCategoryFilter == 'ALL'
        ? _categories
        : _categories.where((c) => c.key == _selectedCategoryFilter).toList();

    return WebsitePageShell(
      breadcrumbs: const [],
      child: _isLoading && _categories.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 120),
              child: Center(child: CircularProgressIndicator()),
            )
          : (_loadError != null && _categories.isEmpty)
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 120, horizontal: 24),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _loadError!,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _loadRemoteByosConfig,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Category Showcase Filter Strip directly under the Website navigation header
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFFFAF9FC),
              border: Border(
                bottom: BorderSide(color: AppColors.borderSubtle),
              ),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: 22,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _CategoryThumbPill(
                        label: 'All Categories',
                        imagePath: 'assets/images/products/salad_byos_custom_studio.png',
                        selected: _selectedCategoryFilter == 'ALL',
                        badge: '$_totalSelectedCount picked',
                        onTap: () =>
                            setState(() => _selectedCategoryFilter = 'ALL'),
                      ),
                      const SizedBox(width: 12),
                      for (final cat in _categories) ...[
                        _CategoryThumbPill(
                          label: cat.label,
                          imagePath: cat.thumbImage,
                          selected: _selectedCategoryFilter == cat.key,
                          badge:
                              '${_categoryCount(cat.key)}/${cat.maxSelections}',
                          onTap: () =>
                              setState(() => _selectedCategoryFilter = cat.key),
                        ),
                        const SizedBox(width: 12),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Main 2-Column Interactive Bowl Studio
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: isDesktop ? 48 : 32,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: isDesktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 8,
                            child: _buildIngredientCategoriesColumn(
                              activeCategories,
                              width,
                            ),
                          ),
                          const SizedBox(width: 40),
                          Expanded(
                            flex: 4,
                            child: _buildStickyBowlSummary(),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildIngredientCategoriesColumn(
                              activeCategories, width),
                          const SizedBox(height: 32),
                          _buildStickyBowlSummary(),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIngredientCategoriesColumn(
    List<_ByosWebCategory> categories,
    double width,
  ) {
    final columns = width >= 1180
        ? 3
        : (width >= 680 ? 3 : (width >= 460 ? 2 : 1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var idx = 0; idx < categories.length; idx++) ...[
          if (idx > 0) const SizedBox(height: 44),
          _buildSingleCategorySection(categories[idx], columns),
        ],
      ],
    );
  }

  Widget _buildSingleCategorySection(_ByosWebCategory cat, int columns) {
    final items =
        _ingredients.where((o) => o.categoryKey == cat.key).toList();
    final catCount = _categoryCount(cat.key);

    final rows = <List<ByosIngredientOption>>[];
    for (var i = 0; i < items.length; i += columns) {
      rows.add(items.sublist(i, math.min(i + columns, items.length)));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cat.label,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandPurple,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cat.description,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.lavenderLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$catCount / ${cat.maxSelections} selected',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandPurple,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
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
                      child: _IngredientPhotoCard(
                        item: rows[r][c],
                        quantity: _quantities[rows[r][c].id] ?? 0,
                        onChanged: (q) => _updateQuantity(rows[r][c], q),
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

  Widget _buildStickyBowlSummary() {
    final selected = _selectedList;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.selectedBorder, width: 1.2),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Visual Bowl Preview + Editable Name
          Row(
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/images/products/salad_byos_custom_studio.png',
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _editingName
                    ? TextField(
                        controller: _nameController,
                        autofocus: true,
                        onSubmitted: (v) {
                          setState(() {
                            _saladName =
                                v.trim().isEmpty ? 'My Custom Salad' : v.trim();
                            _editingName = false;
                          });
                        },
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: Text(
                              _saladName,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.darkCharcoal,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Rename salad',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () {
                              _nameController.text = _saladName;
                              setState(() => _editingName = true);
                            },
                          ),
                        ],
                      ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 2. Live Macro Grid
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF7FD),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _MacroMini(label: 'Cal', value: '$_totalCalories'),
                _MacroMini(
                    label: 'Protein',
                    value: '${_totalProtein.toStringAsFixed(0)}g'),
                _MacroMini(
                    label: 'Carbs', value: '${_totalCarbs.toStringAsFixed(0)}g'),
                _MacroMini(
                    label: 'Fats', value: '${_totalFats.toStringAsFixed(0)}g'),
                _MacroMini(
                    label: 'Fibre', value: '${_totalFibre.toStringAsFixed(0)}g'),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 3. Selected Ingredients Summary List with Photo Thumbnails
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Your Ingredients (${selected.length})',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (selected.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _quantities.clear()),
                  child: const Text('Clear All'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (selected.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Pick fresh greens, proteins, and dressings from the studio cards to compose your bowl.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(
                child: Column(
                  children: selected.map((opt) {
                    final qty = _quantities[opt.id] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          ClipOval(
                            child: SaladovaImage.asset(
                              opt.imagePath,
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opt.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  opt.extraPrice > 0
                                      ? '+₹${(opt.extraPrice * qty).toStringAsFixed(0)}'
                                      : 'Included (${opt.grams * qty}g)',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _updateQuantity(opt, qty - 1),
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 18, color: AppColors.textMuted),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                                minWidth: 28, minHeight: 28),
                          ),
                          Text(
                            '$qty',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: () => _updateQuantity(opt, qty + 1),
                            icon: const Icon(Icons.add_circle_outline,
                                size: 18, color: AppColors.brandPurple),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                                minWidth: 28, minHeight: 28),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

          const Divider(height: 24, color: AppColors.borderSubtle),
          if (_totalSelectedCount > 0) ...[
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Base Salad Bowl',
                    style:
                        TextStyle(fontFamily: 'Poppins', fontSize: 13, color: AppColors.textMuted)),
                Text('₹249',
                    style:
                        TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Selected Add-Ons',
                    style:
                        TextStyle(fontFamily: 'Poppins', fontSize: 13, color: AppColors.textMuted)),
                Text('₹${_extrasTotal.toStringAsFixed(0)}',
                    style: const TextStyle(
                        fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
          ],

          // 4. Bowl Qty + Final Add CTA
          Row(
            children: [
              Container(
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_rounded, size: 18),
                      onPressed: _bowlQuantity > 1
                          ? () => setState(() => _bowlQuantity--)
                          : null,
                    ),
                    Text(
                      '$_bowlQuantity',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_rounded, size: 18),
                      onPressed: () => setState(() => _bowlQuantity++),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _totalSelectedCount > 0 ? _addToCart : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.coral,
                      foregroundColor: AppColors.pureWhite,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _totalSelectedCount > 0
                          ? 'Add Bowl • ₹${_finalTotal.toStringAsFixed(0)}'
                          : 'Pick Ingredients',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryThumbPill extends StatelessWidget {
  final String label;
  final String imagePath;
  final String badge;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryThumbPill({
    required this.label,
    required this.imagePath,
    required this.badge,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPurple : AppColors.pureWhite,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: selected ? AppColors.brandPurple : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: SaladovaImage.asset(
                  imagePath,
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AppColors.pureWhite
                          : AppColors.darkCharcoal,
                    ),
                  ),
                  Text(
                    badge,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AppColors.electricLime
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IngredientPhotoCard extends StatefulWidget {
  final ByosIngredientOption item;
  final int quantity;
  final ValueChanged<int> onChanged;

  const _IngredientPhotoCard({
    required this.item,
    required this.quantity,
    required this.onChanged,
  });

  @override
  State<_IngredientPhotoCard> createState() => _IngredientPhotoCardState();
}

class _IngredientPhotoCardState extends State<_IngredientPhotoCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isSelected = widget.quantity > 0;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final item = widget.item;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => widget.onChanged(isSelected ? 0 : 1),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFAF6FF) : AppColors.pureWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? AppColors.brandPurple
                  : (_hovered ? AppColors.selectedBorder : AppColors.borderSubtle),
              width: isSelected ? 1.8 : 1.0,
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
                        child: SaladovaImage.asset(
                          item.imagePath,
                          fit: BoxFit.cover,
                        ),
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
                          child: Text(
                            item.extraPrice > 0
                                ? '+ ₹${item.extraPrice.toStringAsFixed(0)}'
                                : 'INCLUDED',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: item.extraPrice > 0
                                  ? AppColors.brandPurple
                                  : const Color(0xFF0F8A43),
                            ),
                          ),
                        ),
                      ),
                      if (isSelected)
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
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${item.grams}g • ${item.calories} kcal • ${item.protein.toStringAsFixed(0)}g Protein',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 12),
                      if (!isSelected)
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
                            label: const Text(
                              'Add',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.5,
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

class _MacroMini extends StatelessWidget {
  final String label;
  final String value;

  const _MacroMini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.brandPurple,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
