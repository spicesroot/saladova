import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';

class _IngredientRowDraft {
  final TextEditingController nameCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController unitCtrl;
  final TextEditingController extraGramsCtrl;
  final TextEditingController extraPriceCtrl;
  final TextEditingController imageCtrl;
  String? inventoryItemId;
  bool isVisible;

  _IngredientRowDraft({
    required String name,
    required int qty,
    required String unit,
    required int extraGrams,
    required double extraPrice,
    required String imagePath,
    this.inventoryItemId,
    required this.isVisible,
  })  : nameCtrl = TextEditingController(text: name),
        qtyCtrl = TextEditingController(text: qty.toString()),
        unitCtrl = TextEditingController(text: unit),
        extraGramsCtrl = TextEditingController(text: extraGrams.toString()),
        extraPriceCtrl = TextEditingController(text: extraPrice.toStringAsFixed(0)),
        imageCtrl = TextEditingController(text: imagePath);

  factory _IngredientRowDraft.fromJson(Map<String, dynamic> json) {
    final invId = json['inventoryItemId']?.toString().trim();
    return _IngredientRowDraft(
      name: (json['name'] ?? '').toString(),
      qty: (json['grams'] as num?)?.toInt() ?? 50,
      unit: (json['unit'] ?? 'g').toString(),
      extraGrams: (json['extraGrams'] as num?)?.toInt() ?? 0,
      extraPrice: (json['extraPrice'] as num?)?.toDouble() ?? 0,
      imagePath: (json['imagePath'] ?? '').toString(),
      inventoryItemId: (invId != null && invId.isNotEmpty) ? invId : null,
      isVisible: json['isVisible'] != false,
    );
  }

  Map<String, dynamic> toJson(int order) => {
        'name': nameCtrl.text.trim(),
        'grams': int.tryParse(qtyCtrl.text.trim()) ?? 0,
        'unit': unitCtrl.text.trim().isEmpty ? 'g' : unitCtrl.text.trim(),
        'extraGrams': int.tryParse(extraGramsCtrl.text.trim()) ?? 0,
        'extraPrice': double.tryParse(extraPriceCtrl.text.trim()) ?? 0,
        if (imageCtrl.text.trim().isNotEmpty) 'imagePath': imageCtrl.text.trim(),
        if (inventoryItemId != null && inventoryItemId!.isNotEmpty)
          'inventoryItemId': inventoryItemId,
        'displayOrder': order,
        'isVisible': isVisible,
      };

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
    extraGramsCtrl.dispose();
    extraPriceCtrl.dispose();
    imageCtrl.dispose();
  }
}

class _PackSizeDraft {
  final TextEditingController labelCtrl;
  final TextEditingController amountCtrl;
  final TextEditingController unitCtrl;
  final TextEditingController priceCtrl;
  bool isDefault;
  bool isAvailable;

  _PackSizeDraft({
    required String label,
    required int amount,
    required String unit,
    required double price,
    required this.isDefault,
    required this.isAvailable,
  })  : labelCtrl = TextEditingController(text: label),
        amountCtrl = TextEditingController(text: amount.toString()),
        unitCtrl = TextEditingController(text: unit),
        priceCtrl = TextEditingController(text: price.toStringAsFixed(0));

  factory _PackSizeDraft.fromJson(Map<String, dynamic> json) {
    return _PackSizeDraft(
      label: (json['label'] ?? '').toString(),
      amount: (json['normalizedAmount'] as num?)?.toInt() ?? 500,
      unit: (json['unit'] ?? 'ml').toString(),
      price: (json['price'] as num?)?.toDouble() ?? 280,
      isDefault: json['isDefault'] == true,
      isAvailable: json['isAvailable'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': labelCtrl.text.trim(),
        'normalizedAmount': int.tryParse(amountCtrl.text.trim()) ?? 500,
        'unit': unitCtrl.text.trim().isEmpty ? 'ml' : unitCtrl.text.trim(),
        'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
        'isDefault': isDefault,
        'isAvailable': isAvailable,
      };

  void dispose() {
    labelCtrl.dispose();
    amountCtrl.dispose();
    unitCtrl.dispose();
    priceCtrl.dispose();
  }
}

class ProductFormScreen extends StatefulWidget {
  final AdminSessionController session;
  final String? productId;

  const ProductFormScreen({
    super.key,
    required this.session,
    this.productId,
  });

  bool get isEdit => productId != null && productId!.isNotEmpty;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _skuCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _shortDescCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _portionLabelCtrl = TextEditingController();
  final _dressingCtrl = TextEditingController();
  final _allergensCtrl = TextEditingController();

  // Nutrition & Weight
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatsCtrl = TextEditingController();
  final _fibreCtrl = TextEditingController();
  final _totalWeightCtrl = TextEditingController();

  // Pricing & Bounds
  final _basePriceCtrl = TextEditingController();
  final _baseQtyCtrl = TextEditingController(text: '1');
  final _unitCtrl = TextEditingController(text: 'g');
  final _minQtyCtrl = TextEditingController(text: '1');
  final _maxQtyCtrl = TextEditingController();
  final _stepQtyCtrl = TextEditingController(text: '1');

  List<Map<String, dynamic>> _categories = [];
  String? _categoryId;
  String _productType = 'READY_SALAD';
  String _measurementType = 'FIXED_VARIANT';
  bool _isActive = true;
  bool _isVeg = true;
  bool _isHighProtein = false;
  bool _isSpicy = false;
  bool _isFeatured = false;
  bool _isCustomizable = true;

  final List<_IngredientRowDraft> _ingredients = [];
  final List<_PackSizeDraft> _packSizes = [];
  List<Map<String, dynamic>> _inventoryItems = [];
  List<Map<String, dynamic>> _allAddOns = [];
  final Set<String> _assignedAddOnIds = {};
  Map<String, dynamic> _existingMetadata = {};

  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _skuCtrl.dispose();
    _nameCtrl.dispose();
    _shortDescCtrl.dispose();
    _descCtrl.dispose();
    _imageUrlCtrl.dispose();
    _tagCtrl.dispose();
    _brandCtrl.dispose();
    _portionLabelCtrl.dispose();
    _dressingCtrl.dispose();
    _allergensCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    _fibreCtrl.dispose();
    _totalWeightCtrl.dispose();
    _basePriceCtrl.dispose();
    _baseQtyCtrl.dispose();
    _unitCtrl.dispose();
    _minQtyCtrl.dispose();
    _maxQtyCtrl.dispose();
    _stepQtyCtrl.dispose();
    for (final i in _ingredients) {
      i.dispose();
    }
    for (final p in _packSizes) {
      p.dispose();
    }
    super.dispose();
  }

  String get _selectedCategoryCode {
    final match = _categories.where((c) => c['id']?.toString() == _categoryId);
    return match.isNotEmpty
        ? (match.first['code']?.toString().toUpperCase() ?? '')
        : '';
  }

  bool get _isPantryOrVinegar {
    final code = _selectedCategoryCode;
    return _productType == 'SPICES_ROOTS_PRODUCT' ||
        code == 'VINEGAR' ||
        code == 'OIL' ||
        code == 'SAUCE' ||
        code == 'SPICES' ||
        code == 'SPICES_ROOTS';
  }

  bool get _isLiquidCategory {
    final code = _selectedCategoryCode;
    return code == 'BEVERAGES' || code == 'SMOOTHIES' || _isPantryOrVinegar;
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.session.apiClient.getAdminCategories(),
        widget.session.apiClient.getCatalogInventoryItems(),
        widget.session.apiClient.getCustomizationAddOns(),
      ]);
      final catMaps = results[0].cast<Map<String, dynamic>>();
      final invMaps = results[1].cast<Map<String, dynamic>>();
      final addonMaps = results[2].cast<Map<String, dynamic>>();

      Map<String, dynamic>? existing;
      if (widget.isEdit) {
        existing = await widget.session.apiClient
            .getAdminProductDetail(widget.productId!);
      }

      if (!mounted) return;
      setState(() {
        _categories = catMaps;
        _inventoryItems = invMaps;
        _allAddOns = addonMaps;
        if (existing != null) {
          _categoryId = existing['categoryId']?.toString();
          _skuCtrl.text = existing['sku']?.toString() ?? '';
          _nameCtrl.text = existing['name']?.toString() ?? '';
          _shortDescCtrl.text = existing['shortDescription']?.toString() ?? '';
          _descCtrl.text = existing['description']?.toString() ?? '';
          _imageUrlCtrl.text = existing['imageUrl']?.toString() ?? '';
          _tagCtrl.text = existing['tag']?.toString() ?? '';
          _brandCtrl.text = existing['brand']?.toString() ?? '';
          _portionLabelCtrl.text = existing['portionLabel']?.toString() ?? '';
          _productType = existing['productType']?.toString() ?? 'READY_SALAD';
          _measurementType =
              existing['measurementType']?.toString() ?? 'FIXED_VARIANT';
          _basePriceCtrl.text = formatCatalogNumber(existing['basePrice']);
          _baseQtyCtrl.text = formatCatalogNumber(existing['baseQuantity']);
          _unitCtrl.text = existing['unitOfMeasure']?.toString() ?? 'g';
          _minQtyCtrl.text = formatCatalogNumber(existing['minQuantity']);
          _maxQtyCtrl.text = existing['maxQuantity'] != null
              ? formatCatalogNumber(existing['maxQuantity'])
              : '';
          _stepQtyCtrl.text = formatCatalogNumber(existing['quantityStep']);

          _caloriesCtrl.text = existing['calories']?.toString() ?? '';
          _proteinCtrl.text = existing['protein']?.toString() ?? '';
          _carbsCtrl.text = existing['carbs']?.toString() ?? '';
          _fatsCtrl.text = existing['fats']?.toString() ?? '';
          _fibreCtrl.text = existing['fibre']?.toString() ?? '';
          _totalWeightCtrl.text =
              existing['totalWeightGrams']?.toString() ?? '';

          _isActive = existing['isActive'] == true;
          _isVeg = existing['isVeg'] != false;
          _isHighProtein = existing['isHighProtein'] == true;
          _isSpicy = existing['isSpicy'] == true;
          _isFeatured = existing['isFeatured'] == true;
          _isCustomizable = existing['isCustomizable'] != false;

          final meta =
              (existing['metadataJson'] as Map<String, dynamic>?) ?? {};
          _existingMetadata = Map<String, dynamic>.from(meta);
          _dressingCtrl.text = meta['dressingPairing']?.toString() ?? '';
          final allergens = (meta['allergens'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const <String>[];
          _allergensCtrl.text = allergens.join(', ');

          for (final i in _ingredients) {
            i.dispose();
          }
          _ingredients
            ..clear()
            ..addAll(
              ((meta['ingredientBreakdown'] as List<dynamic>?) ?? const [])
                  .whereType<Map<String, dynamic>>()
                  .map(_IngredientRowDraft.fromJson),
            );

          for (final p in _packSizes) {
            p.dispose();
          }
          _packSizes
            ..clear()
            ..addAll(
              ((meta['packSizes'] as List<dynamic>?) ?? const [])
                  .whereType<Map<String, dynamic>>()
                  .map(_PackSizeDraft.fromJson),
            );

          _assignedAddOnIds
            ..clear()
            ..addAll(
              ((meta['assignedAddOnIds'] as List<dynamic>?) ?? const [])
                  .map((e) => e.toString())
                  .where((e) => e.isNotEmpty),
            );
        } else if (catMaps.isNotEmpty) {
          _categoryId = catMaps.first['id']?.toString();
        }
        _isLoading = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load form data: $e';
        _isLoading = false;
      });
    }
  }

  void _recalculateWeightFromIngredients() {
    var sum = 0;
    for (final row in _ingredients) {
      if (row.isVisible) {
        sum += int.tryParse(row.qtyCtrl.text.trim()) ?? 0;
      }
    }
    if (sum > 0) {
      setState(() {
        _totalWeightCtrl.text = sum.toString();
        if (_portionLabelCtrl.text.trim().isEmpty ||
            _portionLabelCtrl.text.endsWith('portion')) {
          _portionLabelCtrl.text =
              _isLiquidCategory ? '$sum ml' : '${sum}g portion';
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null || _categoryId!.isEmpty) {
      setState(() => _error = 'Please select a category.');
      return;
    }

    final basePrice = double.parse(_basePriceCtrl.text.trim());
    final baseQty = double.parse(_baseQtyCtrl.text.trim());
    final minQty = double.parse(_minQtyCtrl.text.trim());
    final maxQty = _maxQtyCtrl.text.trim().isEmpty
        ? null
        : double.parse(_maxQtyCtrl.text.trim());
    final stepQty = double.parse(_stepQtyCtrl.text.trim());

    if (maxQty != null && maxQty < minQty) {
      setState(() =>
          _error = 'Maximum quantity cannot be less than minimum quantity.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final allergens = _allergensCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final ingredientBreakdown = <Map<String, dynamic>>[];
    for (var i = 0; i < _ingredients.length; i++) {
      if (_ingredients[i].nameCtrl.text.trim().isNotEmpty) {
        ingredientBreakdown.add(_ingredients[i].toJson(i + 1));
      }
    }

    final packSizes = _packSizes
        .where((p) => p.labelCtrl.text.trim().isNotEmpty)
        .map((p) => p.toJson())
        .toList();

    final nextMeta = <String, dynamic>{
      ..._existingMetadata,
      'allergens': allergens,
      'ingredientBreakdown': ingredientBreakdown,
      'packSizes': packSizes,
      'assignedAddOnIds': _assignedAddOnIds.toList(),
      if (_dressingCtrl.text.trim().isNotEmpty)
        'dressingPairing': _dressingCtrl.text.trim(),
    };

    final payload = <String, dynamic>{
      'categoryId': _categoryId,
      'sku': _skuCtrl.text.trim(),
      'name': _nameCtrl.text.trim(),
      'shortDescription': _shortDescCtrl.text.trim().isEmpty
          ? null
          : _shortDescCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'imageUrl': _imageUrlCtrl.text.trim(),
      'productType': _productType,
      'measurementType': _measurementType,
      'basePrice': basePrice,
      'baseQuantity': baseQty,
      'unitOfMeasure': _unitCtrl.text.trim(),
      'minQuantity': minQty,
      'maxQuantity': maxQty,
      'quantityStep': stepQty,
      'tag': _tagCtrl.text.trim().isEmpty ? null : _tagCtrl.text.trim(),
      'brand': _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
      'portionLabel': _portionLabelCtrl.text.trim().isEmpty
          ? null
          : _portionLabelCtrl.text.trim(),
      'calories': int.tryParse(_caloriesCtrl.text.trim()),
      'protein': double.tryParse(_proteinCtrl.text.trim()),
      'carbs': double.tryParse(_carbsCtrl.text.trim()),
      'fats': double.tryParse(_fatsCtrl.text.trim()),
      'fibre': double.tryParse(_fibreCtrl.text.trim()),
      'totalWeightGrams': int.tryParse(_totalWeightCtrl.text.trim()),
      'isVeg': _isVeg,
      'isHighProtein': _isHighProtein,
      'isSpicy': _isSpicy,
      'isFeatured': _isFeatured,
      'isCustomizable': _isCustomizable,
      'metadataJson': nextMeta,
      'isActive': _isActive,
    };

    try {
      if (widget.isEdit) {
        await widget.session.apiClient
            .updateAdminProduct(widget.productId!, payload);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product updated & synced across Website, Android & iOS.'),
          ),
        );
        context.go('/catalog/products/${widget.productId}');
      } else {
        final created =
            await widget.session.apiClient.createAdminProduct(payload);
        final newId = created['data']?['id']?.toString();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product created successfully.')),
        );
        if (newId != null && newId.isNotEmpty) {
          context.go('/catalog/products/$newId');
        } else {
          context.go('/catalog/products');
        }
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSaving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to save product: $e';
        _isSaving = false;
      });
    }
  }

  String? _positiveValidator(String? val, String label) {
    final parsed = double.tryParse(val?.trim() ?? '');
    if (parsed == null || parsed <= 0) {
      return '$label must be > 0';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const AdminLoadingView(label: 'Loading product editor...');
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go(
                  widget.isEdit
                      ? '/catalog/products/${widget.productId}'
                      : '/catalog/products',
                ),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back'),
              ),
              const SizedBox(width: AppSpacing.space3),
              Text(
                widget.isEdit
                    ? 'Edit Product ($_selectedCategoryCode)'
                    : 'Create Shared Product',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpacing.space4),
          ],
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionCard(
                  title: '1. Basic Information, Classification & Media',
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _skuCtrl,
                            decoration: const InputDecoration(
                              labelText: 'SKU *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'SKU is required'
                                : null,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Product Name *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Name is required'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _categoryId,
                            decoration: const InputDecoration(
                              labelText: 'Category *',
                              border: OutlineInputBorder(),
                            ),
                            items: _categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c['id']?.toString(),
                                    child: Text('${c['name']} (${c['code']})'),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _categoryId = val),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _productType,
                            decoration: const InputDecoration(
                              labelText: 'Product Type *',
                              border: OutlineInputBorder(),
                            ),
                            items: kProductTypes
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(productTypeLabel(t)),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _productType = val);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _measurementType,
                            decoration: const InputDecoration(
                              labelText: 'Measurement Type *',
                              border: OutlineInputBorder(),
                            ),
                            items: kMeasurementTypes
                                .map(
                                  (m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(measurementTypeLabel(m)),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _measurementType = val);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _tagCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Badge / Tag (e.g. HIGH PROTEIN • 26g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: _portionLabelCtrl,
                            decoration: InputDecoration(
                              labelText: _isLiquidCategory
                                  ? 'Volume / Portion Label (e.g. 500 ml)'
                                  : 'Serving Label (e.g. 350g portion)',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        if (_isPantryOrVinegar) ...[
                          const SizedBox(width: AppSpacing.space3),
                          Expanded(
                            child: TextFormField(
                              controller: _brandCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Brand (e.g. Merkera / Spices Roots)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    TextFormField(
                      controller: _shortDescCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Short Card Subtitle (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Full Product Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    AdminImageUploadField(
                      apiClient: widget.session.apiClient,
                      controller: _imageUrlCtrl,
                      folder: 'products',
                      label: 'Main Product Image',
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _boolChip('Veg', _isVeg, (v) => setState(() => _isVeg = v)),
                        _boolChip('High Protein', _isHighProtein,
                            (v) => setState(() => _isHighProtein = v)),
                        _boolChip('Spicy', _isSpicy,
                            (v) => setState(() => _isSpicy = v)),
                        _boolChip('Featured / Hot Pick', _isFeatured,
                            (v) => setState(() => _isFeatured = v)),
                        _boolChip('Customizable (Add Toppings)', _isCustomizable,
                            (v) => setState(() => _isCustomizable = v)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.space4),
                _sectionCard(
                  title: '2. Nutrition & Serving Size',
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _caloriesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Calories (kcal)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: _proteinCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Protein (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: _carbsCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Carbs (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: _fatsCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Fats (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: _fibreCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Fibre (g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: TextFormField(
                            controller: _totalWeightCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: _isLiquidCategory
                                  ? 'Volume (ml)'
                                  : 'Serving Weight (g)',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _allergensCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Allergens & Lifestyle Labels (comma-separated)',
                              hintText: 'Gluten-Free, Dairy-Free, Vegan',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        if (!_isPantryOrVinegar) ...[
                          const SizedBox(width: AppSpacing.space3),
                          Expanded(
                            child: TextFormField(
                              controller: _dressingCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Dressing Pairing (Optional)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.space4),
                _sectionCard(
                  title: '3. Ingredients & Recipe Breakdown (What Is Inside)',
                  trailing: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _recalculateWeightFromIngredients,
                        icon: const Icon(Icons.calculate_outlined, size: 16),
                        label: const Text('Sum Weight'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _ingredients.add(
                              _IngredientRowDraft(
                                name: '',
                                qty: 50,
                                unit: _isLiquidCategory ? 'ml' : 'g',
                                extraGrams: 0,
                                extraPrice: 0,
                                imagePath: '',
                                isVisible: true,
                              ),
                            );
                          });
                        },
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add Ingredient'),
                      ),
                    ],
                  ),
                  children: [
                    if (_ingredients.isEmpty)
                      const Text(
                        'No ingredient rows configured yet. Add ingredients to display per-ingredient weights and thumbnails.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ...List.generate(_ingredients.length, (idx) {
                      final ing = _ingredients[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.space3),
                        padding: const EdgeInsets.all(AppSpacing.space3),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.borderSubtle),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Ingredient #${idx + 1}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                const Spacer(),
                                Switch(
                                  value: ing.isVisible,
                                  onChanged: (v) =>
                                      setState(() => ing.isVisible = v),
                                ),
                                IconButton(
                                  onPressed: idx > 0
                                      ? () => setState(() {
                                            final moved =
                                                _ingredients.removeAt(idx);
                                            _ingredients.insert(idx - 1, moved);
                                          })
                                      : null,
                                  icon: const Icon(Icons.arrow_upward_rounded,
                                      size: 16),
                                ),
                                IconButton(
                                  onPressed: idx < _ingredients.length - 1
                                      ? () => setState(() {
                                            final moved =
                                                _ingredients.removeAt(idx);
                                            _ingredients.insert(idx + 1, moved);
                                          })
                                      : null,
                                  icon: const Icon(Icons.arrow_downward_rounded,
                                      size: 16),
                                ),
                                IconButton(
                                  onPressed: () => setState(() {
                                    final removed = _ingredients.removeAt(idx);
                                    removed.dispose();
                                  }),
                                  icon: const Icon(Icons.delete_outline,
                                      size: 16, color: AppColors.coral),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: ing.nameCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Ingredient Name',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: ing.qtyCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Qty (g/ml)',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: ing.unitCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Unit',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String?>(
                              initialValue: _inventoryItems.any(
                                      (iv) => iv['id']?.toString() == ing.inventoryItemId)
                                  ? ing.inventoryItemId
                                  : null,
                              decoration: const InputDecoration(
                                labelText: 'Linked Kitchen Inventory Item (Stock Deduction)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Display Only (No Stock Link)'),
                                ),
                                ..._inventoryItems.map(
                                  (iv) => DropdownMenuItem<String?>(
                                    value: iv['id']?.toString(),
                                    child: Text(
                                      '${iv['sku']} · ${iv['name']} (${iv['unitOfMeasure']})',
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (val) =>
                                  setState(() => ing.inventoryItemId = val),
                            ),
                            const SizedBox(height: 8),
                            AdminImageUploadField(
                              apiClient: widget.session.apiClient,
                              controller: ing.imageCtrl,
                              folder: 'products',
                              label: 'Ingredient Thumbnail (Optional)',
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: AppSpacing.space4),
                _sectionCard(
                  title: '4. Pack Sizes & Variants (Vinegar / Beverages / Pantry)',
                  trailing: OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _packSizes.add(
                          _PackSizeDraft(
                            label: '500 ml Bottle',
                            amount: 500,
                            unit: 'ml',
                            price: double.tryParse(_basePriceCtrl.text) ?? 280,
                            isDefault: _packSizes.isEmpty,
                            isAvailable: true,
                          ),
                        );
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Pack Size'),
                  ),
                  children: [
                    if (_packSizes.isEmpty)
                      const Text(
                        'No custom pack-size variants configured. Standard base price & quantity apply.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ...List.generate(_packSizes.length, (idx) {
                      final pack = _packSizes[idx];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: pack.labelCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Label (e.g. 500 ml Bottle)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: pack.amountCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Amount',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: pack.unitCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Unit (ml/g)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: pack.priceCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Price (₹)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(() {
                                final removed = _packSizes.removeAt(idx);
                                removed.dispose();
                              }),
                              icon: const Icon(Icons.delete_outline,
                                  size: 18, color: AppColors.coral),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: AppSpacing.space4),
                if (_isCustomizable && _allAddOns.isNotEmpty) ...[
                  _sectionCard(
                    title:
                        '6. Customize Your Salad — Assigned Add-Ons (${_assignedAddOnIds.length} selected)',
                    trailing: Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => setState(() {
                            _assignedAddOnIds.addAll(
                              _allAddOns.map((a) => a['id'].toString()),
                            );
                          }),
                          child: const Text('Select All'),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _assignedAddOnIds.clear()),
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    children: [
                      const Text(
                        'Explicitly choose which Extra Toppings, Proteins, Cheeses, Fruits & Dips appear for this product on Website, Android & iOS.',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: AppSpacing.space3),
                      ...['TOPPINGS', 'PROTEIN', 'CHEESE', 'FRUITS_NUTS', 'DIPS']
                          .map((group) {
                        final groupItems = _allAddOns
                            .where((a) => a['categoryKey']?.toString() == group)
                            .toList();
                        if (groupItems.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkCharcoal,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: groupItems.map((addon) {
                                  final id = addon['id'].toString();
                                  final selected =
                                      _assignedAddOnIds.contains(id);
                                  return FilterChip(
                                    label: Text(
                                      '${addon['name']} · ${addon['grams']}g · ₹${addon['price']}',
                                    ),
                                    selected: selected,
                                    onSelected: (v) {
                                      setState(() {
                                        if (v) {
                                          _assignedAddOnIds.add(id);
                                        } else {
                                          _assignedAddOnIds.remove(id);
                                        }
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space4),
                ],
                _sectionCard(
                  title: '5. Pricing, Quantity Bounds & Availability',
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _basePriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Base Price (₹) *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) =>
                                _positiveValidator(v, 'Base price'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: _baseQtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Base Quantity *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) =>
                                _positiveValidator(v, 'Base quantity'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: _unitCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Unit of Measure *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Unit is required'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _minQtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Min Quantity *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) =>
                                _positiveValidator(v, 'Min quantity'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: _maxQtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Max Quantity (Optional)',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              return _positiveValidator(v, 'Max quantity');
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        Expanded(
                          child: TextFormField(
                            controller: _stepQtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Quantity Step *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) =>
                                _positiveValidator(v, 'Quantity step'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active in Customer Catalogue'),
                      subtitle: const Text(
                        'Inactive products remain preserved for historical orders and recipes.',
                      ),
                      value: _isActive,
                      onChanged: (val) => setState(() => _isActive = val),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: _isSaving
                              ? null
                              : () => context.go('/catalog/products'),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: AppSpacing.space3),
                        FilledButton(
                          onPressed: _isSaving ? null : _save,
                          child: Text(
                            _isSaving
                                ? 'Saving...'
                                : (widget.isEdit
                                    ? 'Save & Sync Product'
                                    : 'Create Product'),
                          ),
                        ),
                      ],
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

  Widget _boolChip(String label, bool value, ValueChanged<bool> onChanged) {
    return FilterChip(
      label: Text(label),
      selected: value,
      onSelected: onChanged,
    );
  }

  Widget _sectionCard({
    required String title,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.space5),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
              const Spacer(),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          ...children,
        ],
      ),
    );
  }
}
