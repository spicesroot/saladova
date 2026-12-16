import 'package:flutter/material.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../models/cart_item.dart';
import '../services/byos_remote_loader.dart';

class ByosIngredientOption {
  final String id;
  final String name;
  final String categoryKey;
  final int grams;
  final double extraPrice;
  final int calories;
  final double protein;
  final double carbs;
  final double fats;
  final double fibre;
  final bool isInStock;
  final int maxPortions;
  final String imagePath;

  const ByosIngredientOption({
    required this.id,
    required this.name,
    this.categoryKey = 'BASE',
    this.grams = 50,
    this.extraPrice = 0.0,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    this.fibre = 0.5,
    this.isInStock = true,
    this.maxPortions = 5,
    this.imagePath = '',
  });
}

class _ByosCategoryMeta {
  final String key;
  final String label;
  final bool isMandatory;
  final int minSelections;
  final int maxSelections;

  const _ByosCategoryMeta({
    required this.key,
    required this.label,
    this.isMandatory = false,
    this.minSelections = 0,
    required this.maxSelections,
  });
}

class ByosStepperSheet extends StatefulWidget {
  final Function(CartItem item) onAddByosToCart;
  final String confirmButtonLabel;
  final bool isFullPage;
  final VoidCallback? onAfterAddToCart;

  const ByosStepperSheet({
    super.key,
    required this.onAddByosToCart,
    this.confirmButtonLabel = 'Add to Cart',
    this.isFullPage = false,
    this.onAfterAddToCart,
  });

  @override
  State<ByosStepperSheet> createState() => _ByosStepperSheetState();
}

class _ByosStepperSheetState extends State<ByosStepperSheet> {
  double _baseSaladPrice = 249.0;

  // Editable custom salad name state
  late final TextEditingController _nameController;
  final FocusNode _nameFocusNode = FocusNode();
  bool _isEditingName = false;
  String _saladName = 'My Custom Salad';

  // Multi-category browsing state (no wizard steps)
  String _selectedCategoryKey = '';
  int _saladQuantity = 1;

  // Selected ingredient quantities: ingredient id -> count
  final Map<String, int> _selectedQuantities = {};

  // Dynamic backend-driven categories & ingredients
  List<_ByosCategoryMeta> _categories = const [];
  List<ByosIngredientOption> _allIngredients = const [];
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _saladName);
    _loadRemoteByosConfig();
  }

  void _applyRemoteConfig(ByosRemoteConfigData remote) {
    final nextCategories = remote.categories
        .map(
          (c) => _ByosCategoryMeta(
            key: c.key,
            label: c.label,
            isMandatory: c.isMandatory,
            minSelections: c.minSelections,
            maxSelections: c.maxSelections,
          ),
        )
        .toList();
    final nextIngredients = remote.ingredients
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
    _categories = nextCategories;
    _allIngredients = nextIngredients;
    if (!_categories.any((c) => c.key == _selectedCategoryKey) &&
        _categories.isNotEmpty) {
      _selectedCategoryKey = _categories.first.key;
    }
    if (_selectedQuantities.isEmpty) {
      for (final cat in _categories) {
        if (cat.isMandatory || cat.minSelections > 0) {
          final firstAvail = _allIngredients.where(
            (i) => i.categoryKey == cat.key && i.isInStock,
          );
          if (firstAvail.isNotEmpty) {
            _selectedQuantities[firstAvail.first.id] = 1;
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
    _nameFocusNode.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // COMPUTED SELECTIONS, NUTRITION & PRICING (Single source of truth)
  // ---------------------------------------------------------------------------
  List<ByosIngredientOption> get _selectedIngredients =>
      _allIngredients.where((opt) => (_selectedQuantities[opt.id] ?? 0) > 0).toList();

  int get _totalSelectedCount =>
      _selectedQuantities.values.fold(0, (sum, count) => sum + count);

  int _categorySelectedCount(String categoryKey) {
    int count = 0;
    for (final opt in _allIngredients) {
      if (opt.categoryKey == categoryKey) {
        count += (_selectedQuantities[opt.id] ?? 0);
      }
    }
    return count;
  }

  _ByosCategoryMeta get _activeCategoryMeta =>
      _categories.firstWhere((c) => c.key == _selectedCategoryKey);

  List<ByosIngredientOption> get _activeCategoryIngredients =>
      _allIngredients.where((opt) => opt.categoryKey == _selectedCategoryKey).toList();

  double get _unitPrice {
    if (_totalSelectedCount == 0) return 0.0;
    double price = _baseSaladPrice;
    for (final opt in _allIngredients) {
      final qty = _selectedQuantities[opt.id] ?? 0;
      if (qty > 0) {
        price += opt.extraPrice * qty;
      }
    }
    return price;
  }

  double get _finalTotal => _unitPrice * _saladQuantity;

  int get _totalCalories {
    int cal = 0;
    for (final opt in _allIngredients) {
      cal += opt.calories * (_selectedQuantities[opt.id] ?? 0);
    }
    return cal;
  }

  double get _totalProtein {
    double prot = 0.0;
    for (final opt in _allIngredients) {
      prot += opt.protein * (_selectedQuantities[opt.id] ?? 0);
    }
    return prot;
  }

  double get _totalCarbs {
    double carbs = 0.0;
    for (final opt in _allIngredients) {
      carbs += opt.carbs * (_selectedQuantities[opt.id] ?? 0);
    }
    return carbs;
  }

  double get _totalFats {
    double fats = 0.0;
    for (final opt in _allIngredients) {
      fats += opt.fats * (_selectedQuantities[opt.id] ?? 0);
    }
    return fats;
  }

  double get _totalFibre {
    double fibre = 0.0;
    for (final opt in _allIngredients) {
      fibre += opt.fibre * (_selectedQuantities[opt.id] ?? 0);
    }
    return fibre;
  }

  // ---------------------------------------------------------------------------
  // ACTIONS
  // ---------------------------------------------------------------------------
  void _commitSaladName() {
    final trimmed = _nameController.text.trim();
    setState(() {
      _saladName = trimmed.isEmpty ? 'My Custom Salad' : trimmed;
      _nameController.text = _saladName;
      _isEditingName = false;
    });
  }

  void _updateIngredientQuantity(ByosIngredientOption opt, int newQty) {
    final meta = _categories.firstWhere((c) => c.key == opt.categoryKey);
    final currentOptQty = _selectedQuantities[opt.id] ?? 0;
    final currentCatCount = _categorySelectedCount(opt.categoryKey);

    if (newQty > currentOptQty && !opt.isInStock) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF272139),
            duration: const Duration(seconds: 2),
            content: Text('${opt.name} is currently out of stock.'),
          ),
        );
      return;
    }

    if (newQty > currentOptQty && newQty > opt.maxPortions) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF272139),
            duration: const Duration(seconds: 2),
            content: Text('Maximum ${opt.maxPortions} portions allowed for ${opt.name}.'),
          ),
        );
      return;
    }

    if (newQty > currentOptQty && currentCatCount >= meta.maxSelections) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF272139),
            duration: const Duration(seconds: 1),
            content: Text('Maximum ${meta.maxSelections} selections allowed in ${meta.label}.'),
          ),
        );
      return;
    }

    setState(() {
      if (newQty <= 0) {
        _selectedQuantities.remove(opt.id);
      } else {
        _selectedQuantities[opt.id] = newQty;
      }
    });
  }

  void _clearCategory(String categoryKey) {
    setState(() {
      for (final opt in _allIngredients) {
        if (opt.categoryKey == categoryKey) {
          _selectedQuantities.remove(opt.id);
        }
      }
    });
  }

  void _clearAll() {
    setState(() {
      _selectedQuantities.clear();
    });
  }

  void _handleAddToCart() {
    if (_totalSelectedCount == 0) return;

    for (final cat in _categories) {
      final count = _categorySelectedCount(cat.key);
      final minRequired = cat.isMandatory
          ? (cat.minSelections > 0 ? cat.minSelections : 1)
          : cat.minSelections;
      if (minRequired > 0 && count < minRequired) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF272139),
              content: Text(
                'Please select at least $minRequired option(s) in ${cat.label}.',
              ),
            ),
          );
        return;
      }
    }

    final selectionsList = _selectedQuantities.entries
        .where((e) => e.value > 0)
        .map((e) => {'ingredientId': e.key, 'portions': e.value})
        .toList();

    final customItem = CartItem(
      id: 'byos-${DateTime.now().millisecondsSinceEpoch}',
      name: _saladName,
      price: _unitPrice,
      quantity: _saladQuantity,
      image: 'assets/images/products/salad_byos_custom_studio.png',
      tag: 'CUSTOM BYOS • $_totalCalories KCAL',
      subtitle: '$_totalCalories kcal • ${_totalProtein.toStringAsFixed(1)}g Protein',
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

    widget.onAddByosToCart(customItem);
    if (widget.onAfterAddToCart != null) {
      widget.onAfterAddToCart!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.pop(context);
    }
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth >= 600;
    final crossAxisCount = isTablet ? (screenWidth >= 960 ? 5 : 4) : 3;
    final activeMeta = _activeCategoryMeta;
    final activeCount = _categorySelectedCount(activeMeta.key);
    final activeItems = _activeCategoryIngredients;
    final selectedItems = _selectedIngredients;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: widget.isFullPage
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      constraints: widget.isFullPage
          ? const BoxConstraints()
          : BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.94,
            ),
      child: Column(
        children: [
          // 1. TOP HANDLE (Modal only), STUDIO BADGE & EDITABLE SALAD NAME
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              widget.isFullPage ? 16 : 10,
              widget.isFullPage ? 16 : 10,
              8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SaladovaNutritionBadge(text: 'LIVE BYOS STUDIO'),
                    if (!widget.isFullPage) ...[
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCD7E6),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF272139), size: 22),
                        onPressed: () => Navigator.pop(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                _buildEditableSaladName(),
              ],
            ),
          ),

          // 2. LIVE 5-MACRO NUTRITION SUMMARY BAR
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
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
                  _buildNutritionPill(
                    icon: Icons.local_fire_department_rounded,
                    iconColor: const Color(0xFFFF866B),
                    label: 'CALORIES',
                    value: '$_totalCalories',
                    unit: 'kcal',
                  ),
                  _buildNutritionDivider(),
                  _buildNutritionPill(
                    icon: Icons.fitness_center_rounded,
                    iconColor: const Color(0xFF500073),
                    label: 'PROTEIN',
                    value: _totalProtein.toStringAsFixed(1),
                    unit: 'g',
                  ),
                  _buildNutritionDivider(),
                  _buildNutritionPill(
                    icon: Icons.grain_rounded,
                    iconColor: const Color(0xFFD99B26),
                    label: 'CARBS',
                    value: _totalCarbs.toStringAsFixed(1),
                    unit: 'g',
                  ),
                  _buildNutritionDivider(),
                  _buildNutritionPill(
                    icon: Icons.opacity_rounded,
                    iconColor: const Color(0xFFE25252),
                    label: 'FAT',
                    value: _totalFats.toStringAsFixed(1),
                    unit: 'g',
                  ),
                  _buildNutritionDivider(),
                  _buildNutritionPill(
                    icon: Icons.eco_rounded,
                    iconColor: const Color(0xFF4CAF50),
                    label: 'FIBRE',
                    value: _totalFibre.toStringAsFixed(1),
                    unit: 'g',
                  ),
                ],
              ),
            ),
          ),

          const Divider(height: 1, color: Color(0xFFECE7F4)),

          // 3. SCROLLABLE CONTENT: SELECTED ITEMS + CATEGORY TABS + INGREDIENT GRID
          Expanded(
            child: _isLoading && _categories.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : (_loadError != null && _categories.isEmpty)
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _loadError!,
                              style: const TextStyle(color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _loadRemoteByosConfig,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // A. SELECTED ITEMS SECTION
                  _buildSelectedItemsSection(selectedItems),
                  const SizedBox(height: 14),

                  // B. EXACT 6 HORIZONTALLY SCROLLABLE CATEGORY TABS
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 7),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final isSelected = cat.key == _selectedCategoryKey;
                        final catCount = _categorySelectedCount(cat.key);

                        return InkWell(
                          onTap: () => setState(() => _selectedCategoryKey = cat.key),
                          borderRadius: BorderRadius.circular(20),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFF500073) : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected ? AppColors.selectedBorder : const Color(0xFFDCD7E6),
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  cat.label,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11.5,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    color: isSelected ? Colors.white : const Color(0xFF272139),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.white.withValues(alpha: 0.2)
                                        : (catCount > 0
                                            ? const Color(0xFF500073).withValues(alpha: 0.1)
                                            : const Color(0xFFF3F0F8)),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$catCount/${cat.maxSelections}',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? Colors.white
                                          : (catCount > 0 ? const Color(0xFF500073) : const Color(0xFF8C869B)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // C. ACTIVE CATEGORY SUB-HEADER WITH COUNT & CLEAR BUTTON
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            activeMeta.label,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF272139),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4EFFA),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${activeMeta.label} $activeCount/${activeMeta.maxSelections}',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF500073),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (activeCount > 0)
                        InkWell(
                          onTap: () => _clearCategory(activeMeta.key),
                          borderRadius: BorderRadius.circular(6),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            child: Text(
                              'Clear',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFFF866B),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // D. 3-COLUMN COMPACT INGREDIENT GRID
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 156,
                    ),
                    itemCount: activeItems.length,
                    itemBuilder: (context, index) {
                      final opt = activeItems[index];
                      final qty = _selectedQuantities[opt.id] ?? 0;
                      return _ByosIngredientCard(
                        item: opt,
                        quantity: qty,
                        onChanged: (newQty) => _updateIngredientQuantity(opt, newQty),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // 4. FIXED BOTTOM ACTION AREA (Quantity Selector + Final Price + Add to Cart)
          _buildBottomActionBar(),
        ],
      ),
    );
  }

  Widget _buildEditableSaladName() {
    if (_isEditingName) {
      return Row(
        children: [
          Expanded(
            child: TextField(
              controller: _nameController,
              focusNode: _nameFocusNode,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF272139),
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                hintText: 'My Custom Salad',
                filled: true,
                fillColor: const Color(0xFFF9F7FC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.selectedBorder, width: 1.2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.selectedBorder, width: 1.2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.selectedBorder, width: 1.4),
                ),
              ),
              onSubmitted: (_) => _commitSaladName(),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: _commitSaladName,
            icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF500073), size: 24),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      );
    }

    return InkWell(
      onTap: () {
        setState(() {
          _nameController.text = _saladName;
          _isEditingName = true;
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              _saladName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF272139),
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.edit_outlined,
            size: 17,
            color: Color(0xFF500073),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedItemsSection(List<ByosIngredientOption> selectedItems) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8FD),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFECE7F4), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text(
                    'Selected Items',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF272139),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF500073),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_totalSelectedCount',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              if (_totalSelectedCount > 0)
                InkWell(
                  onTap: _clearAll,
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      'Clear All',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFFF866B),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (selectedItems.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'No ingredients selected yet. Pick items below to build your bowl.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: Color(0xFF8C869B),
                ),
              ),
            )
          else
            SizedBox(
              height: 66,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: selectedItems.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final opt = selectedItems[index];
                  final qty = _selectedQuantities[opt.id] ?? 0;
                  final itemTotal = opt.extraPrice * qty;

                  return Container(
                    width: 196,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2DFEC), width: 0.9),
                    ),
                    child: Row(
                      children: [
                        ClipOval(
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: SaladovaImage.asset(opt.imagePath, fit: BoxFit.cover),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                opt.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF272139),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    itemTotal > 0 ? '+₹${itemTotal.toStringAsFixed(0)}' : 'Included',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: itemTotal > 0 ? const Color(0xFF500073) : const Color(0xFF0F8A43),
                                    ),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF6F3FA),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () => _updateIngredientQuantity(opt, qty - 1),
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                            child: Icon(Icons.remove, size: 11, color: Color(0xFF500073)),
                                          ),
                                        ),
                                        Text(
                                          '$qty',
                                          style: const TextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF272139),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () => _updateIngredientQuantity(opt, qty + 1),
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                            child: Icon(Icons.add, size: 11, color: Color(0xFF500073)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () => _updateIngredientQuantity(opt, 0),
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(Icons.close_rounded, size: 14, color: Color(0xFF8C869B)),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar() {
    final canAdd = _totalSelectedCount > 0;
    final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
    final padBottom = MediaQuery.paddingOf(context).bottom;
    final bottomInset = viewBottom > padBottom ? viewBottom : padBottom;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 14 + bottomInset),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFECE7F4), width: 1.0)),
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
          // Salad Quantity Selector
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
                  onPressed: _saladQuantity > 1 ? () => setState(() => _saladQuantity--) : null,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                ),
                Text(
                  '$_saladQuantity',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF272139),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add, size: 16),
                  color: const Color(0xFF500073),
                  onPressed: () => setState(() => _saladQuantity++),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Final Price + Add to Cart Button
          Expanded(
            child: ElevatedButton(
              onPressed: canAdd ? _handleAddToCart : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF866B),
                disabledBackgroundColor: const Color(0xFFE5DFEC),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.confirmButtonLabel,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    '₹${_finalTotal.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14.5,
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
  }

  Widget _buildNutritionPill({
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
                fontSize: 11.5,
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
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 7.5,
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

class _ByosIngredientCard extends StatelessWidget {
  final ByosIngredientOption item;
  final int quantity;
  final ValueChanged<int> onChanged;

  const _ByosIngredientCard({
    required this.item,
    required this.quantity,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = quantity > 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(5, 7, 5, 7),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF500073).withValues(alpha: 0.03) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppColors.selectedBorder : const Color(0xFFECE7F4),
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
          // Circular Ingredient Image
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFF9F7FC),
              border: Border.all(
                color: isSelected ? AppColors.selectedBorder : const Color(0xFFEBE7F2),
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: ClipOval(
              child: SaladovaImage.asset(item.imagePath, fit: BoxFit.cover),
            ),
          ),

          // Ingredient Name
          SizedBox(
            height: 26,
            child: Center(
              child: Text(
                item.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF272139),
                  height: 1.18,
                ),
              ),
            ),
          ),

          // Serving Weight & Price Row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                  item.extraPrice > 0 ? '+ ₹${item.extraPrice.toStringAsFixed(0)}' : 'Included',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: item.extraPrice > 0 ? 10.5 : 9,
                    fontWeight: FontWeight.w700,
                    color: item.extraPrice > 0 ? const Color(0xFF500073) : const Color(0xFF0F8A43),
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),

          // Selection / Quantity Controls
          if (quantity == 0)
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
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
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
                    onTap: () => onChanged(quantity - 1),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      child: Icon(Icons.remove, size: 12, color: Colors.white),
                    ),
                  ),
                  Text(
                    '$quantity',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  InkWell(
                    onTap: () => onChanged(quantity + 1),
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
