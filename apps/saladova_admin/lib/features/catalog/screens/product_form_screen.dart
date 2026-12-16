import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../../../core/api/admin_api_exception.dart';
import '../../../core/auth/admin_session_controller.dart';
import '../../../core/widgets/admin_image_field.dart';
import '../../../core/widgets/admin_state_widgets.dart';
import '../catalog_helpers.dart';
import '../category_form_config.dart';

class _IngredientRowDraft {
  final TextEditingController nameCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController unitCtrl;
  final TextEditingController extraGramsCtrl;
  final TextEditingController extraPriceCtrl;
  final TextEditingController imageCtrl;
  final String groupKey;
  final String libraryId;
  String? inventoryItemId;
  bool isVisible;

  _IngredientRowDraft({
    required String name,
    int? qty,
    required String unit,
    required int extraGrams,
    required double extraPrice,
    required String imagePath,
    this.groupKey = 'OTHER',
    this.libraryId = '',
    this.inventoryItemId,
    required this.isVisible,
  })  : nameCtrl = TextEditingController(text: name),
        qtyCtrl = TextEditingController(
          text: (qty != null && qty > 0) ? qty.toString() : '',
        ),
        unitCtrl = TextEditingController(text: unit),
        extraGramsCtrl = TextEditingController(text: extraGrams.toString()),
        extraPriceCtrl = TextEditingController(
          text: extraPrice > 0 ? formatCatalogNumber(extraPrice) : '',
        ),
        imageCtrl = TextEditingController(text: imagePath);

  factory _IngredientRowDraft.fromJson(Map<String, dynamic> json) {
    final invId = json['inventoryItemId']?.toString().trim();
    final rawGrams = (json['grams'] as num?)?.toInt();
    return _IngredientRowDraft(
      name: (json['name'] ?? '').toString(),
      qty: (rawGrams != null && rawGrams > 0) ? rawGrams : null,
      unit: (json['unit'] ?? 'g').toString(),
      extraGrams: (json['extraGrams'] as num?)?.toInt() ?? 0,
      extraPrice: (json['extraPrice'] as num?)?.toDouble() ?? 0,
      imagePath: (json['imagePath'] ?? '').toString(),
      groupKey: (json['groupKey'] ?? 'OTHER').toString().toUpperCase(),
      libraryId: (json['libraryId'] ?? '').toString(),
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
        if (groupKey.isNotEmpty) 'groupKey': groupKey,
        if (libraryId.isNotEmpty) 'libraryId': libraryId,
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
  String unit;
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
        unit = normalizeUnit(unit),
        priceCtrl = TextEditingController(text: price.toStringAsFixed(0));

  static String normalizeUnit(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'g' || lower == 'kg' || lower == 'grams' || lower == 'gram') {
      return 'g';
    }
    return 'ml';
  }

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

  Map<String, dynamic> toJson() {
    final amt = int.tryParse(amountCtrl.text.trim()) ?? 0;
    final prc = double.tryParse(priceCtrl.text.trim()) ?? 0;
    final cleanLabel =
        labelCtrl.text.trim().isNotEmpty ? labelCtrl.text.trim() : '$amt $unit';
    return {
      'label': cleanLabel,
      'normalizedAmount': amt,
      'unit': unit,
      'price': prc,
      'isDefault': isDefault,
      'isAvailable': isAvailable,
    };
  }

  void dispose() {
    labelCtrl.dispose();
    amountCtrl.dispose();
    priceCtrl.dispose();
  }
}

class _ConfigOptionDraft {
  final String id;
  final TextEditingController nameCtrl;
  final TextEditingController valueCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController orderCtrl;
  bool isDefault;
  bool isAvailable;

  _ConfigOptionDraft({
    required this.id,
    String name = '',
    String value = '',
    double price = 0,
    int displayOrder = 0,
    this.isDefault = false,
    this.isAvailable = true,
  })  : nameCtrl = TextEditingController(text: name),
        valueCtrl = TextEditingController(text: value),
        priceCtrl = TextEditingController(text: price.toStringAsFixed(0)),
        orderCtrl = TextEditingController(text: displayOrder.toString());

  factory _ConfigOptionDraft.fromModel(ProductConfigOption o) =>
      _ConfigOptionDraft(
        id: o.id,
        name: o.name,
        value: o.value,
        price: o.price,
        displayOrder: o.displayOrder,
        isDefault: o.isDefault,
        isAvailable: o.isAvailable,
      );

  ProductConfigOption toModel(int fallbackOrder) => ProductConfigOption(
        id: id,
        name: nameCtrl.text.trim(),
        value: valueCtrl.text.trim().isEmpty
            ? nameCtrl.text.trim()
            : valueCtrl.text.trim(),
        price: double.tryParse(priceCtrl.text.trim()) ?? 0.0,
        isAvailable: isAvailable,
        isDefault: isDefault,
        displayOrder: int.tryParse(orderCtrl.text.trim()) ?? fallbackOrder,
      );

  void dispose() {
    nameCtrl.dispose();
    valueCtrl.dispose();
    priceCtrl.dispose();
    orderCtrl.dispose();
  }
}

class _ConfigGroupDraft {
  final String id;
  final TextEditingController nameCtrl;
  final TextEditingController minCtrl;
  final TextEditingController maxCtrl;
  final TextEditingController orderCtrl;
  ProductSelectionType selectionType;
  ProductPricingMode pricingMode;
  bool isRequired;
  final List<_ConfigOptionDraft> options;

  _ConfigGroupDraft({
    required this.id,
    String name = '',
    this.selectionType = ProductSelectionType.singleSelectNoDefault,
    this.pricingMode = ProductPricingMode.addOn,
    this.isRequired = true,
    int minSelections = 1,
    int? maxSelections = 1,
    int displayOrder = 0,
    List<_ConfigOptionDraft>? options,
  })  : nameCtrl = TextEditingController(text: name),
        minCtrl = TextEditingController(text: minSelections.toString()),
        maxCtrl = TextEditingController(
          text: maxSelections != null ? maxSelections.toString() : '',
        ),
        orderCtrl = TextEditingController(text: displayOrder.toString()),
        options = options ?? [];

  factory _ConfigGroupDraft.fromModel(ProductOptionGroup g) =>
      _ConfigGroupDraft(
        id: g.id,
        name: g.name,
        selectionType: g.selectionType,
        pricingMode: g.pricingMode,
        isRequired: g.isRequired,
        minSelections: g.minSelections,
        maxSelections: g.maxSelections,
        displayOrder: g.displayOrder,
        options: g.options.map(_ConfigOptionDraft.fromModel).toList(),
      );

  ProductOptionGroup toModel(int fallbackOrder) => ProductOptionGroup(
        id: id,
        name: nameCtrl.text.trim(),
        selectionType: selectionType,
        pricingMode: pricingMode,
        isRequired: isRequired,
        minSelections: int.tryParse(minCtrl.text.trim()) ?? 0,
        maxSelections: maxCtrl.text.trim().isEmpty
            ? null
            : int.tryParse(maxCtrl.text.trim()),
        displayOrder: int.tryParse(orderCtrl.text.trim()) ?? fallbackOrder,
        options: List.generate(
          options.length,
          (i) => options[i].toModel(i),
        ),
      );

  void dispose() {
    nameCtrl.dispose();
    minCtrl.dispose();
    maxCtrl.dispose();
    orderCtrl.dispose();
    for (final o in options) {
      o.dispose();
    }
  }
}

class ProductFormScreen extends StatefulWidget {
  final AdminSessionController session;
  final String? productId;
  final String? initialCategoryId;
  final String? initialProductType;
  final String? duplicateFromId;

  const ProductFormScreen({
    super.key,
    required this.session,
    this.productId,
    this.initialCategoryId,
    this.initialProductType,
    this.duplicateFromId,
  });

  bool get isEdit => productId != null && productId!.isNotEmpty;
  bool get isDuplicate =>
      !isEdit && duplicateFromId != null && duplicateFromId!.isNotEmpty;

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
  final _pantryIngredientsCtrl = TextEditingController();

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
  bool _hasInheritedCategory = false;
  bool _skuManuallyEdited = false;
  late final String _autoSkuSuffix =
      (DateTime.now().millisecondsSinceEpoch % 9000 + 1000).toString();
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
  final List<_ConfigGroupDraft> _configGroups = [];
  List<Map<String, dynamic>> _ingredientLibraryGroups = [];
  Map<String, dynamic> _existingMetadata = {};
  List<Map<String, dynamic>> _copiedPricingTiers = [];
  String? _duplicateSourceName;
  String? _duplicateSourceSku;
  String? _createdProductId;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isImageUploading = false;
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
    _pantryIngredientsCtrl.dispose();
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
    for (final g in _configGroups) {
      g.dispose();
    }
    super.dispose();
  }

  String get _selectedCategoryCode {
    final match = _categories.where((c) => c['id']?.toString() == _categoryId);
    return match.isNotEmpty
        ? (match.first['code']?.toString().toUpperCase() ?? '')
        : '';
  }

  CategoryFormFieldConfig get _fieldConfig =>
      CategoryFormRegistry.forCategoryCode(_selectedCategoryCode);

  bool get _isPantryOrVinegar {
    final code = _selectedCategoryCode;
    return _productType == 'SPICES_ROOTS_PRODUCT' ||
        code == 'VINEGAR' ||
        code == 'OIL' ||
        code == 'SAUCE' ||
        code == 'SPICES' ||
        code == 'SPICES_ROOTS';
  }

  bool get _isFreshMenu {
    final match = _categories.where((c) => c['id']?.toString() == _categoryId);
    if (match.isNotEmpty) {
      final div = match.first['division']?.toString().toUpperCase();
      if (div == 'FRESH_FOOD') return true;
      if (div == 'NATURAL_PRODUCTS') return false;
    }
    return !_isPantryOrVinegar;
  }

  bool get _isLiquidCategory {
    final code = _selectedCategoryCode;
    return code == 'BEVERAGES' || code == 'SMOOTHIES' || _isPantryOrVinegar;
  }

  String get _pantryPackUnit {
    final code = _selectedCategoryCode;
    if (code == 'VINEGAR' ||
        code == 'OIL' ||
        code == 'SAUCE' ||
        code == 'BEVERAGES' ||
        code == 'SMOOTHIES') {
      return 'ml';
    }
    return 'g';
  }

  String _generateAutoSku(String categoryCode, String productName) {
    final cleanCat = categoryCode
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final cleanName = productName
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final catPart = cleanCat.isNotEmpty ? cleanCat : 'PROD';
    final namePart = cleanName.isNotEmpty ? cleanName : 'ITEM';
    final base = '$catPart-$namePart';
    final maxBaseLen = 50 - '-$_autoSkuSuffix'.length;
    final clipped =
        base.length > maxBaseLen ? base.substring(0, maxBaseLen) : base;
    return '$clipped-$_autoSkuSuffix'.replaceAll(RegExp(r'-+'), '-');
  }

  void _refreshAutoSkuIfAllowed() {
    if (_skuManuallyEdited || widget.isEdit) return;
    _skuCtrl.text = _generateAutoSku(_selectedCategoryCode, _nameCtrl.text);
  }

  String _generateDuplicateSku(String sourceSku) {
    final clean = sourceSku
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9_-]'), '-');
    final suffix = (DateTime.now().millisecondsSinceEpoch % 10000)
        .toString()
        .padLeft(4, '0');
    final prefix = clean.isEmpty ? 'PROD' : clean;
    final maxPrefixLen = 50 - '-COPY-$suffix'.length;
    final clipped =
        prefix.length > maxPrefixLen ? prefix.substring(0, maxPrefixLen) : prefix;
    return '$clipped-COPY-$suffix';
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final sourceId =
          widget.isEdit ? widget.productId : widget.duplicateFromId;
      final ctx = await widget.session.apiClient.getAdminProductFormContext(
        productId: sourceId,
        categoryId: widget.initialCategoryId,
      );
      final catMaps =
          ((ctx['categories'] as List<dynamic>?) ?? const [])
              .cast<Map<String, dynamic>>();
      final libMap = ctx['ingredientLibrary'] as Map<String, dynamic>?;
      final libGroups = ((libMap?['groups'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final libItems = ((libMap?['items'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final existing = ctx['product'] as Map<String, dynamic>?;

      if (!mounted) return;
      setState(() {
        _categories = catMaps;
        _ingredientLibraryGroups = libGroups;

        final savedBreakdownByName = <String, Map<String, dynamic>>{};
        final savedBreakdownList = <Map<String, dynamic>>[];
        if (existing != null) {
          _categoryId = existing['categoryId']?.toString();
          _hasInheritedCategory =
              _categoryId != null && _categoryId!.isNotEmpty;
          final sourceSku = existing['sku']?.toString() ?? '';
          final sourceName = existing['name']?.toString() ?? '';
          if (widget.isDuplicate) {
            _duplicateSourceName = sourceName;
            _duplicateSourceSku = sourceSku;
            _skuManuallyEdited = false;
            _skuCtrl.text = _generateDuplicateSku(sourceSku);
            _nameCtrl.text = '$sourceName (Copy)';
            _copiedPricingTiers =
                ((existing['pricingTiers'] as List<dynamic>?) ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
          } else {
            _skuManuallyEdited = true;
            _skuCtrl.text = sourceSku;
            _nameCtrl.text = sourceName;
          }
          _shortDescCtrl.text = existing['shortDescription']?.toString() ?? '';
          _descCtrl.text = existing['description']?.toString() ?? '';
          _imageUrlCtrl.text = (existing['imageUrl']?.toString() ?? '').trim();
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

          _isActive = widget.isDuplicate ? false : (existing['isActive'] == true);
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

          for (final raw
              in ((meta['ingredientBreakdown'] as List<dynamic>?) ?? const [])
                  .whereType<Map<String, dynamic>>()) {
            final key = (raw['name'] ?? '').toString().trim().toLowerCase();
            if (key.isEmpty) continue;
            savedBreakdownByName[key] = raw;
            savedBreakdownList.add(raw);
          }

          final metaIngredients = (meta['ingredients'] as List<dynamic>?)
                  ?.map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toList() ??
              const <String>[];
          if (metaIngredients.isNotEmpty) {
            _pantryIngredientsCtrl.text = metaIngredients.join(', ');
          } else if (savedBreakdownList.isNotEmpty) {
            _pantryIngredientsCtrl.text = savedBreakdownList
                .where((r) => r['isVisible'] != false)
                .map((r) => (r['name'] ?? '').toString().trim())
                .where((n) => n.isNotEmpty)
                .join(', ');
          }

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

          for (final g in _configGroups) {
            g.dispose();
          }
          final rawCfg = (meta['configurationGroups'] as List<dynamic>?) ?? const [];
          _configGroups
            ..clear()
            ..addAll(
              rawCfg
                  .whereType<Map<String, dynamic>>()
                  .map((g) => ProductOptionGroup.fromJson(g))
                  .map(_ConfigGroupDraft.fromModel),
            );
        } else if (catMaps.isNotEmpty) {
          final preCat = widget.initialCategoryId;
          final hasPre = preCat != null &&
              catMaps.any((c) => c['id']?.toString() == preCat);
          final defaultSalad = catMaps
              .where((c) => c['code']?.toString().toUpperCase() == 'SALADS')
              .firstOrNull;
          _categoryId = hasPre
              ? preCat
              : (defaultSalad?['id']?.toString() ??
                  catMaps.first['id']?.toString());
          _hasInheritedCategory = hasPre;
          _skuManuallyEdited = false;
          _skuCtrl.text =
              _generateAutoSku(_selectedCategoryCode, _nameCtrl.text);
          if (widget.initialProductType != null &&
              kProductTypes.contains(widget.initialProductType)) {
            _productType = widget.initialProductType!;
          }
        }

        for (final i in _ingredients) {
          i.dispose();
        }
        _ingredients.clear();
        final defaultUnit = _isLiquidCategory ? 'ml' : 'g';
        final loadedNamesLower = <String>{};
        for (final item in libItems) {
          final name = (item['name'] ?? '').toString().trim();
          if (name.isEmpty) continue;
          final key = name.toLowerCase();
          if (!loadedNamesLower.add(key)) continue;
          final saved = savedBreakdownByName[key];
          final libPrice = (item['price'] as num?)?.toDouble() ?? 0;
          final savedPrice = (saved?['extraPrice'] as num?)?.toDouble();
          final rawGrams = (saved?['grams'] as num?)?.toInt();
          final invId = saved?['inventoryItemId']?.toString().trim();
          _ingredients.add(
            _IngredientRowDraft(
              name: name,
              qty: (rawGrams != null && rawGrams > 0) ? rawGrams : null,
              unit: (saved?['unit'] ?? defaultUnit).toString(),
              extraGrams: (saved?['extraGrams'] as num?)?.toInt() ?? 0,
              extraPrice: (savedPrice != null && savedPrice > 0)
                  ? savedPrice
                  : libPrice,
              imagePath: (item['imagePath'] ?? saved?['imagePath'] ?? '')
                  .toString()
                  .trim(),
              groupKey:
                  (item['groupKey'] ?? 'OTHER').toString().toUpperCase(),
              libraryId: (item['id'] ?? '').toString(),
              inventoryItemId:
                  (invId != null && invId.isNotEmpty) ? invId : null,
              isVisible: saved?['isVisible'] != false,
            ),
          );
        }
        for (final saved in savedBreakdownList) {
          final name = (saved['name'] ?? '').toString().trim();
          if (name.isEmpty) continue;
          if (!loadedNamesLower.add(name.toLowerCase())) continue;
          _ingredients.add(_IngredientRowDraft.fromJson(saved));
        }

        _isLoading = false;
      });
      if (existing == null &&
          _categoryId != null &&
          _categoryId!.isNotEmpty &&
          libMap?['categoryId']?.toString() != _categoryId) {
        _loadLibraryForCategory(_categoryId!);
      }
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

  String _resolveLibraryImageUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('assets/')) {
      return 'https://saladova-web.vercel.app/assets/$trimmed';
    }
    if (trimmed.startsWith('/')) {
      return 'https://saladova-api-saladovawork-3445.vercel.app$trimmed';
    }
    return trimmed;
  }

  Future<void> _loadLibraryForCategory(String categoryId) async {
    try {
      final libMap = await widget.session.apiClient.getIngredientLibrary(
        categoryId: categoryId,
        includeHidden: false,
      );
      if (!mounted || _categoryId != categoryId) return;
      final libGroups = ((libMap['groups'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final libItems = ((libMap['items'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      setState(() {
        _ingredientLibraryGroups = libGroups;
        for (final i in _ingredients) {
          i.dispose();
        }
        _ingredients.clear();
        final defaultUnit = _isLiquidCategory ? 'ml' : 'g';
        final loaded = <String>{};
        for (final item in libItems) {
          final name = (item['name'] ?? '').toString().trim();
          if (name.isEmpty || !loaded.add(name.toLowerCase())) continue;
          final price = (item['price'] as num?)?.toDouble() ?? 0;
          _ingredients.add(
            _IngredientRowDraft(
              name: name,
              qty: null,
              unit: defaultUnit,
              extraGrams: 0,
              extraPrice: price,
              imagePath: (item['imagePath'] ?? '').toString().trim(),
              groupKey: (item['groupKey'] ?? 'OTHER').toString().toUpperCase(),
              libraryId: (item['id'] ?? '').toString(),
              isVisible: true,
            ),
          );
        }
      });
    } catch (_) {
      // Keep current state cleanly if category library fetch fails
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
    if (_isImageUploading) {
      setState(() => _error = 'Please wait for the product image upload to finish.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null || _categoryId!.isEmpty) {
      setState(() => _error = 'Please select a category.');
      return;
    }
    if (_skuCtrl.text.trim().isEmpty) {
      _skuCtrl.text = _generateAutoSku(_selectedCategoryCode, _nameCtrl.text);
    }

    final cfg = _fieldConfig;
    double? basePrice = double.tryParse(_basePriceCtrl.text.trim());
    if (!_isFreshMenu && _packSizes.isNotEmpty) {
      for (final p in _packSizes) {
        final amt = int.tryParse(p.amountCtrl.text.trim()) ?? 0;
        final prc = double.tryParse(p.priceCtrl.text.trim()) ?? 0;
        if (amt <= 0 || prc <= 0) {
          setState(() => _error =
              'Every pack size must have a positive numeric Amount and Price.');
          return;
        }
      }
      if (!_packSizes.any((p) => p.isDefault)) {
        _packSizes.first.isDefault = true;
      }
      final defPack = _packSizes.firstWhere((p) => p.isDefault);
      basePrice = double.tryParse(defPack.priceCtrl.text.trim());
    }
    final useBounds = _isFreshMenu && cfg.showBaseQuantity;
    final baseQty = useBounds
        ? double.tryParse(_baseQtyCtrl.text.trim())
        : (double.tryParse(_baseQtyCtrl.text.trim()) ?? 1.0);
    final minQty = (_isFreshMenu && cfg.showMinQuantity)
        ? double.tryParse(_minQtyCtrl.text.trim())
        : (double.tryParse(_minQtyCtrl.text.trim()) ?? 1.0);
    final maxQty = (!_isFreshMenu ||
            !cfg.showMaxQuantity ||
            _maxQtyCtrl.text.trim().isEmpty)
        ? null
        : double.tryParse(_maxQtyCtrl.text.trim());
    final stepQty = (_isFreshMenu && cfg.showQuantityStep)
        ? double.tryParse(_stepQtyCtrl.text.trim())
        : (double.tryParse(_stepQtyCtrl.text.trim()) ?? 1.0);

    if (basePrice == null ||
        baseQty == null ||
        minQty == null ||
        stepQty == null ||
        (_isFreshMenu &&
            cfg.showMaxQuantity &&
            _maxQtyCtrl.text.trim().isNotEmpty &&
            maxQty == null)) {
      setState(() => _error = 'Please enter valid numeric pricing and quantity values.');
      return;
    }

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
    final pantryIngredients = <String>[];
    if (_isFreshMenu) {
      for (var i = 0; i < _ingredients.length; i++) {
        final ing = _ingredients[i];
        if (ing.nameCtrl.text.trim().isEmpty) continue;
        final qty = int.tryParse(ing.qtyCtrl.text.trim()) ?? 0;
        final price = double.tryParse(ing.extraPriceCtrl.text.trim()) ?? 0;
        final hasInv =
            ing.inventoryItemId != null && ing.inventoryItemId!.isNotEmpty;
        if (qty > 0 || price > 0 || hasInv) {
          ingredientBreakdown.add(ing.toJson(ingredientBreakdown.length + 1));
        }
      }
    } else {
      final rawList = _pantryIngredientsCtrl.text
          .split(RegExp(r'[,\n]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      pantryIngredients.addAll(rawList);
      final existingByName = <String, Map<String, dynamic>>{};
      for (final raw
          in ((_existingMetadata['ingredientBreakdown'] as List<dynamic>?) ??
                  const [])
              .whereType<Map<String, dynamic>>()) {
        final key = (raw['name'] ?? '').toString().trim().toLowerCase();
        if (key.isNotEmpty) existingByName[key] = raw;
      }
      for (var i = 0; i < rawList.length; i++) {
        final name = rawList[i];
        final prev = existingByName[name.toLowerCase()];
        if (prev != null) {
          ingredientBreakdown.add({
            ...prev,
            'name': name,
            'isVisible': true,
            'displayOrder': i + 1,
          });
        } else {
          ingredientBreakdown.add({
            'name': name,
            'unit': _pantryPackUnit,
            'isVisible': true,
            'displayOrder': i + 1,
          });
        }
      }
    }

    final packSizes = _isFreshMenu
        ? <Map<String, dynamic>>[]
        : _packSizes
            .where((p) => p.labelCtrl.text.trim().isNotEmpty)
            .map((p) => p.toJson())
            .toList();

    final configModels = <ProductOptionGroup>[];

    final nextMeta = <String, dynamic>{
      ..._existingMetadata,
      'allergens': allergens,
      'ingredientBreakdown': ingredientBreakdown,
      if (!_isFreshMenu) 'ingredients': pantryIngredients,
      'packSizes': packSizes,
      'configurationGroups': configModels.map((g) => g.toJson()).toList(),
      if (_isFreshMenu && _dressingCtrl.text.trim().isNotEmpty)
        'dressingPairing': _dressingCtrl.text.trim(),
    };
    nextMeta.remove('assignedAddOnIds');

    final payload = <String, dynamic>{
      'categoryId': _categoryId,
      'sku': _skuCtrl.text.trim(),
      'name': _nameCtrl.text.trim(),
      'shortDescription': _shortDescCtrl.text.trim().isEmpty
          ? null
          : _shortDescCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'imageUrl': _imageUrlCtrl.text.trim(),
      'productType': _isFreshMenu ? _productType : 'SPICES_ROOTS_PRODUCT',
      'measurementType': _isFreshMenu ? _measurementType : 'FIXED_VARIANT',
      'basePrice': basePrice,
      'baseQuantity': baseQty,
      'unitOfMeasure': _isFreshMenu ? _unitCtrl.text.trim() : _pantryPackUnit,
      'minQuantity': minQty,
      'maxQuantity': maxQty,
      'quantityStep': stepQty,
      if (_isFreshMenu) ...{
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
      },
      'isVeg': _isVeg,
      'isHighProtein': _isFreshMenu ? _isHighProtein : false,
      'isSpicy': _isFreshMenu ? _isSpicy : false,
      'isFeatured': _isFreshMenu ? _isFeatured : false,
      'isCustomizable': _isFreshMenu ? _isCustomizable : false,
      'metadataJson': nextMeta,
      'isActive': _isActive,
    };

    try {
      if (widget.isEdit) {
        await widget.session.apiClient
            .updateAdminProduct(widget.productId!, payload);
        if (!mounted) return;
        SaladovaNotification.showSuccess(
          context,
          'Product updated & synced across Website, Android & iOS.',
        );
        context.go('/catalog/products/${widget.productId}');
      } else {
        var newId = _createdProductId;
        if (newId == null || newId.isEmpty) {
          final created =
              await widget.session.apiClient.createAdminProduct(payload);
          newId = created['data']?['id']?.toString();
          if (newId != null && newId.isNotEmpty) {
            _createdProductId = newId;
          }
        }
        if (widget.isDuplicate &&
            _copiedPricingTiers.isNotEmpty &&
            newId != null &&
            newId.isNotEmpty) {
          await Future.wait(
            _copiedPricingTiers.map(
              (t) => widget.session.apiClient.createPricingTier(
                newId!,
                minQty: parseCatalogInt(t['minQty'], 1),
                maxQty: t['maxQty'] != null ? parseCatalogInt(t['maxQty']) : null,
                unitPrice: parseCatalogDouble(t['unitPrice']),
              ),
            ),
          );
          widget.session.apiClient.invalidateCache('/admin/catalog');
        }
        if (!mounted) return;
        final savedName = _nameCtrl.text.trim();
        SaladovaNotification.showSuccess(
          context,
          widget.isDuplicate
              ? 'Product duplicated successfully! "$savedName" created as new item.'
              : 'Product created successfully! "$savedName" has been saved.',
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
    if (_error != null &&
        (((widget.isEdit || widget.isDuplicate) && _skuCtrl.text.isEmpty) ||
            _categories.isEmpty)) {
      return AdminErrorBanner(message: _error!, onRetry: _load);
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
                      : widget.isDuplicate
                          ? '/catalog/products/${widget.duplicateFromId}'
                          : '/catalog/products',
                ),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back'),
              ),
              const SizedBox(width: AppSpacing.space3),
              Text(
                widget.isEdit
                    ? 'Edit Product ($_selectedCategoryCode)'
                    : widget.isDuplicate
                        ? 'Duplicate Product (Creating New)'
                        : 'Create Shared Product',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkCharcoal,
                ),
              ),
            ],
          ),
          if (widget.isDuplicate) ...[
            const SizedBox(height: AppSpacing.space3),
            CatalogInfoNotice(
              icon: Icons.copy_all_outlined,
              text:
                  'Creating a new product copied from "${_duplicateSourceName ?? 'Original'}" (${_duplicateSourceSku ?? ''}). '
                  'A new SKU has been generated and visibility defaults to Inactive (Draft). '
                  '${_copiedPricingTiers.isNotEmpty ? '${_copiedPricingTiers.length} pricing tier(s) will also be copied. ' : ''}'
                  'Saving creates a separate product without modifying the original.',
            ),
          ],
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
                if (!_isFreshMenu) ...[
                  _sectionCard(
                    title: '1. Product Details & Media',
                    children: [
                      AdminImageUploadField(
                        apiClient: widget.session.apiClient,
                        controller: _imageUrlCtrl,
                        folder: 'products',
                        label: 'Product Image',
                        onUploadingChanged: (uploading) {
                          if (mounted) {
                            setState(() => _isImageUploading = uploading);
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.space3),
                      Row(
                        children: [
                          if (_hasInheritedCategory)
                            Expanded(
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Product Category',
                                  border: OutlineInputBorder(),
                                ),
                                child: Builder(
                                  builder: (_) {
                                    final matched = _categories.where(
                                      (c) =>
                                          c['id']?.toString() == _categoryId,
                                    );
                                    final label = matched.isNotEmpty
                                        ? '${matched.first['name']} (${matched.first['code']})'
                                        : _selectedCategoryCode;
                                    return Text(
                                      label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            )
                          else
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: _categoryId,
                                decoration: const InputDecoration(
                                  labelText: 'Product Category *',
                                  border: OutlineInputBorder(),
                                ),
                                items: _categories
                                    .map(
                                      (c) => DropdownMenuItem(
                                        value: c['id']?.toString(),
                                        child: Text(
                                          '${c['name']} (${c['code']})',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  setState(() {
                                    _categoryId = val;
                                    if (!widget.isEdit) {
                                      _unitCtrl.text = _pantryPackUnit;
                                    }
                                  });
                                  _refreshAutoSkuIfAllowed();
                                  if (val != null &&
                                      val.isNotEmpty &&
                                      _isFreshMenu) {
                                    _loadLibraryForCategory(val);
                                  }
                                },
                              ),
                            ),
                          const SizedBox(width: AppSpacing.space3),
                          Expanded(
                            child: TextFormField(
                              controller: _skuCtrl,
                              decoration: InputDecoration(
                                labelText: 'SKU (Auto-generated)',
                                helperText: widget.isEdit
                                    ? 'Unique product SKU (editable)'
                                    : 'Auto-generated from category & name',
                                border: const OutlineInputBorder(),
                              ),
                              onChanged: (v) {
                                _skuManuallyEdited = v.trim().isNotEmpty;
                              },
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
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Product Name *',
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (_) => _refreshAutoSkuIfAllowed(),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Name is required'
                                  : null,
                            ),
                          ),
                          if (_packSizes.isEmpty) ...[
                            const SizedBox(width: AppSpacing.space3),
                            Expanded(
                              child: TextFormField(
                                controller: _basePriceCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.]')),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Base Price (₹) *',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) =>
                                    _positiveValidator(v, 'Base price'),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.space3),
                      TextFormField(
                        controller: _shortDescCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          hintText: 'Short summary shown on product cards',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space4),
                  _sectionCard(
                    title: '2. Pack Sizes & Variants',
                    trailing: OutlinedButton.icon(
                      onPressed: () {
                        final unit = _pantryPackUnit;
                        final defaultAmount = unit == 'ml' ? 500 : 250;
                        final defaultLabel = unit == 'ml'
                            ? '$defaultAmount ml Bottle'
                            : '$defaultAmount g Pack';
                        setState(() {
                          _packSizes.add(
                            _PackSizeDraft(
                              label: defaultLabel,
                              amount: defaultAmount,
                              unit: unit,
                              price:
                                  double.tryParse(_basePriceCtrl.text) ?? 280,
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
                        Text(
                          _pantryPackUnit == 'ml'
                              ? 'Add bottle/pack sizes in ml (e.g. 750 ml, 500 ml, 200 ml) with individual prices.'
                              : 'Add pack sizes in grams (e.g. 100 g, 250 g, 500 g) with individual prices.',
                          style: const TextStyle(color: AppColors.textMuted),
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
                                  decoration: InputDecoration(
                                    labelText: _pantryPackUnit == 'ml'
                                        ? 'Label (e.g. 750 ml Bottle)'
                                        : 'Label (e.g. 250 g Pack)',
                                    isDense: true,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: pack.amountCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Amount *',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: pack.unit,
                                  decoration: const InputDecoration(
                                    labelText: 'Unit *',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'ml', child: Text('ml')),
                                    DropdownMenuItem(
                                        value: 'g', child: Text('g')),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => pack.unit = val);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: pack.priceCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                        RegExp(r'[0-9.]')),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Price (₹) *',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => setState(() {
                                  final removed = _packSizes.removeAt(idx);
                                  if (removed.isDefault &&
                                      _packSizes.isNotEmpty) {
                                    _packSizes.first.isDefault = true;
                                  }
                                  if (_packSizes.isEmpty &&
                                      _basePriceCtrl.text.trim().isEmpty) {
                                    _basePriceCtrl.text =
                                        removed.priceCtrl.text.trim();
                                  }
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
                  _sectionCard(
                    title: '3. About, Ingredients & Allergen Information',
                    children: [
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'About the Product',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space3),
                      TextFormField(
                        controller: _pantryIngredientsCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Ingredients',
                          hintText:
                              'Comma-separated (e.g. Oak-Aged Red Wine Ferment)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space3),
                      TextFormField(
                        controller: _allergensCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Allergen & Quality Information',
                          hintText:
                              'Comma-separated (e.g. Sulfite-Free, Unpasteurized, Raw)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.space3),
                      Material(
                        type: MaterialType.transparency,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Active in Customer Catalogue'),
                          subtitle: const Text(
                            'Inactive products remain preserved for historical orders.',
                          ),
                          value: _isActive,
                          onChanged: (val) => setState(() => _isActive = val),
                        ),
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
                          FilledButton.icon(
                            onPressed: _isSaving ? null : _save,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined, size: 18),
                            label: Text(
                              _isSaving
                                  ? 'Saving...'
                                  : (widget.isEdit
                                      ? 'Save Changes'
                                      : 'Create Product'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ] else ...[
                _sectionCard(
                  title: '1. Basic Information, Classification & Media',
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _skuCtrl,
                            decoration: InputDecoration(
                              labelText: 'SKU (Auto-generated)',
                              helperText: widget.isEdit
                                  ? 'Unique product SKU (editable)'
                                  : 'Auto-generated from category & name (editable)',
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              _skuManuallyEdited = v.trim().isNotEmpty;
                            },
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
                            onChanged: (_) => _refreshAutoSkuIfAllowed(),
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
                        if (_hasInheritedCategory)
                          Expanded(
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Category',
                                border: OutlineInputBorder(),
                              ),
                              child: Builder(
                                builder: (_) {
                                  final matched = _categories.where(
                                    (c) => c['id']?.toString() == _categoryId,
                                  );
                                  final label = matched.isNotEmpty
                                      ? '${matched.first['name']} (${matched.first['code']})'
                                      : _selectedCategoryCode;
                                  return Text(
                                    label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  );
                                },
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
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
                              onChanged: (val) {
                                setState(() => _categoryId = val);
                                _refreshAutoSkuIfAllowed();
                                if (val != null && val.isNotEmpty) {
                                  _loadLibraryForCategory(val);
                                }
                              },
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
                        if (_fieldConfig.showMeasurementType) ...[
                          const SizedBox(width: AppSpacing.space3),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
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
                      onUploadingChanged: (uploading) {
                        if (mounted) {
                          setState(() => _isImageUploading = uploading);
                        }
                      },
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
                  trailing: _ingredients.isNotEmpty
                      ? OutlinedButton.icon(
                          onPressed: _recalculateWeightFromIngredients,
                          icon: const Icon(Icons.calculate_outlined, size: 16),
                          label: const Text('Sum Weight'),
                        )
                      : null,
                  children: [
                    if (_ingredients.isEmpty)
                      const Text(
                        'No ingredients loaded from Ingredients & Toppings yet.',
                        style: TextStyle(color: AppColors.textMuted),
                      )
                    else
                      Builder(
                        builder: (context) {
                          final groupLabels = <String, String>{
                            for (final g in _ingredientLibraryGroups)
                              (g['key'] ?? '').toString().toUpperCase():
                                  (g['label'] ?? g['key'] ?? '').toString(),
                          };
                          final orderedKeys = <String>[
                            for (final g in _ingredientLibraryGroups)
                              (g['key'] ?? '').toString().toUpperCase(),
                          ];
                          for (final ing in _ingredients) {
                            if (!orderedKeys.contains(ing.groupKey)) {
                              orderedKeys.add(ing.groupKey);
                            }
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: orderedKeys.map((gKey) {
                              final groupRows = _ingredients
                                  .where((i) => i.groupKey == gKey)
                                  .toList();
                              if (groupRows.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final label =
                                  groupLabels[gKey] ?? 'Other Ingredients';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$label (${groupRows.length})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.darkCharcoal,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...groupRows.map((ing) {
                                      final imgUrl = _resolveLibraryImageUrl(
                                          ing.imageCtrl.text);
                                      final unitLabel =
                                          ing.unitCtrl.text.trim().isEmpty
                                              ? (_isLiquidCategory
                                                  ? 'ml'
                                                  : 'g')
                                              : ing.unitCtrl.text.trim();
                                      return Container(
                                        key: ObjectKey(ing),
                                        margin: const EdgeInsets.only(
                                            bottom: AppSpacing.space2),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: AppColors.pureWhite,
                                          border: Border.all(
                                              color: AppColors.borderSubtle),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              clipBehavior: Clip.antiAlias,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF6F7F9),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                    color:
                                                        AppColors.borderSubtle),
                                              ),
                                              child: imgUrl.isNotEmpty
                                                  ? Image.network(
                                                      imgUrl,
                                                      fit: BoxFit.cover,
                                                      errorBuilder:
                                                          (_, __, ___) =>
                                                              const Icon(
                                                        Icons.eco_outlined,
                                                        size: 16,
                                                        color:
                                                            AppColors.textMuted,
                                                      ),
                                                    )
                                                  : const Icon(
                                                      Icons.eco_outlined,
                                                      size: 16,
                                                      color:
                                                          AppColors.textMuted,
                                                    ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                ing.nameCtrl.text.trim(),
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.darkCharcoal,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            SizedBox(
                                              width: 100,
                                              child: TextFormField(
                                                controller: ing.qtyCtrl,
                                                keyboardType:
                                                    TextInputType.number,
                                                textAlign: TextAlign.right,
                                                decoration: InputDecoration(
                                                  labelText: 'Qty',
                                                  hintText: '0',
                                                  suffixText: unitLabel,
                                                  isDense: true,
                                                  contentPadding:
                                                      const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 10,
                                                          vertical: 9),
                                                  border:
                                                      const OutlineInputBorder(),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            SizedBox(
                                              width: 96,
                                              child: TextFormField(
                                                controller: ing.extraPriceCtrl,
                                                keyboardType:
                                                    const TextInputType
                                                        .numberWithOptions(
                                                        decimal: true),
                                                textAlign: TextAlign.right,
                                                decoration:
                                                    const InputDecoration(
                                                  labelText: 'Price',
                                                  hintText: '0',
                                                  prefixText: '₹',
                                                  isDense: true,
                                                  contentPadding:
                                                      EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 9),
                                                  border: OutlineInputBorder(),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                  ],
                ),
                if (!_isFreshMenu && _fieldConfig.showPackSizes) ...[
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
                              child: DropdownButtonFormField<String>(
                                initialValue: pack.unit,
                                decoration: const InputDecoration(
                                  labelText: 'Unit *',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                      value: 'ml', child: Text('ml')),
                                  DropdownMenuItem(
                                      value: 'g', child: Text('g')),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => pack.unit = val);
                                  }
                                },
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
                ],
                if (!_isFreshMenu && _fieldConfig.showConfigurationGroups) ...[
                  const SizedBox(height: AppSpacing.space4),
                  _sectionCard(
                    title: '6. Product Configuration & Selection Groups',
                  trailing: TextButton.icon(
                    onPressed: () {
                      setState(() {
                        final ts = DateTime.now().millisecondsSinceEpoch;
                        _configGroups.add(
                          _ConfigGroupDraft(
                            id: 'grp_$ts',
                            name: 'Size / Option',
                            displayOrder: _configGroups.length,
                            options: [
                              _ConfigOptionDraft(
                                id: 'opt_${ts}_1',
                                name: 'Option 1',
                                displayOrder: 0,
                              ),
                            ],
                          ),
                        );
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Option Group'),
                  ),
                  children: [
                    if (_configGroups.isEmpty)
                      const Text(
                        'No custom option groups configured. Add groups for single-select, optional, or multi-select options with explicit defaults.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ...List.generate(_configGroups.length, (gIdx) {
                      final grp = _configGroups[gIdx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F7FC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: grp.nameCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Group Name *',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: DropdownButtonFormField<ProductSelectionType>(
                                    initialValue: grp.selectionType,
                                    decoration: const InputDecoration(
                                      labelText: 'Selection Type',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                    items: ProductSelectionType.values
                                        .map((t) => DropdownMenuItem(
                                              value: t,
                                              child: Text(t.wireName,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 12)),
                                            ))
                                        .toList(),
                                    onChanged: (v) {
                                      if (v == null) return;
                                      setState(() {
                                        grp.selectionType = v;
                                        grp.isRequired = v == ProductSelectionType.singleOption ||
                                            v == ProductSelectionType.singleSelectWithDefault ||
                                            v == ProductSelectionType.singleSelectNoDefault;
                                        if (v.isSingleSelect) {
                                          grp.minCtrl.text = grp.isRequired ? '1' : '0';
                                          grp.maxCtrl.text = '1';
                                        }
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: DropdownButtonFormField<ProductPricingMode>(
                                    initialValue: grp.pricingMode,
                                    decoration: const InputDecoration(
                                      labelText: 'Pricing',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: ProductPricingMode.addOn,
                                        child: Text('Add-on (+₹)', style: TextStyle(fontSize: 12)),
                                      ),
                                      DropdownMenuItem(
                                        value: ProductPricingMode.replaceBase,
                                        child: Text('Replace Base', style: TextStyle(fontSize: 12)),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) setState(() => grp.pricingMode = v);
                                    },
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove Group',
                                  onPressed: () => setState(() {
                                    _configGroups.removeAt(gIdx).dispose();
                                  }),
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                SizedBox(
                                  width: 90,
                                  child: TextFormField(
                                    controller: grp.minCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Min',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 90,
                                  child: TextFormField(
                                    controller: grp.maxCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Max',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 80,
                                  child: TextFormField(
                                    controller: grp.orderCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Order',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Checkbox(
                                  value: grp.isRequired,
                                  onChanged: (v) => setState(() => grp.isRequired = v ?? false),
                                ),
                                const Text('Required', style: TextStyle(fontSize: 12.5)),
                                const Spacer(),
                                TextButton.icon(
                                  onPressed: () => setState(() {
                                    grp.options.add(
                                      _ConfigOptionDraft(
                                        id: 'opt_${DateTime.now().millisecondsSinceEpoch}',
                                        displayOrder: grp.options.length,
                                      ),
                                    );
                                  }),
                                  icon: const Icon(Icons.add, size: 15),
                                  label: const Text('Add Option'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...List.generate(grp.options.length, (oIdx) {
                              final opt = grp.options[oIdx];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        controller: opt.nameCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Option Name',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: TextFormField(
                                        controller: opt.valueCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Value',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    SizedBox(
                                      width: 85,
                                      child: TextFormField(
                                        controller: opt.priceCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Price ₹',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    SizedBox(
                                      width: 60,
                                      child: TextFormField(
                                        controller: opt.orderCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Ord',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    Tooltip(
                                      message: 'Default',
                                      child: Checkbox(
                                        value: opt.isDefault,
                                        onChanged: (v) {
                                          setState(() {
                                            if (grp.selectionType.isSingleSelect &&
                                                (v == true)) {
                                              for (final other in grp.options) {
                                                other.isDefault = false;
                                              }
                                            }
                                            opt.isDefault = v ?? false;
                                          });
                                        },
                                      ),
                                    ),
                                    const Text('Def', style: TextStyle(fontSize: 11)),
                                    Tooltip(
                                      message: 'Available',
                                      child: Checkbox(
                                        value: opt.isAvailable,
                                        onChanged: (v) => setState(
                                            () => opt.isAvailable = v ?? true),
                                      ),
                                    ),
                                    const Text('Avail', style: TextStyle(fontSize: 11)),
                                    IconButton(
                                      onPressed: () => setState(() {
                                        grp.options.removeAt(oIdx).dispose();
                                      }),
                                      icon: const Icon(Icons.close, size: 17, color: Colors.red),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      );
                    }),
                  ],
                  ),
                ],
                const SizedBox(height: AppSpacing.space4),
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
                        if (_fieldConfig.showBaseQuantity) ...[
                          const SizedBox(width: AppSpacing.space3),
                          Expanded(
                            child: TextFormField(
                              controller: _baseQtyCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Base Quantity *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  _positiveValidator(v, 'Base quantity'),
                            ),
                          ),
                        ],
                        if (_fieldConfig.showUnitOfMeasure) ...[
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
                      ],
                    ),
                    if (_fieldConfig.showMinQuantity ||
                        _fieldConfig.showMaxQuantity ||
                        _fieldConfig.showQuantityStep) ...[
                      const SizedBox(height: AppSpacing.space3),
                      Row(
                        children: [
                          if (_fieldConfig.showMinQuantity)
                            Expanded(
                              child: TextFormField(
                                controller: _minQtyCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Min Quantity *',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) =>
                                    _positiveValidator(v, 'Min quantity'),
                              ),
                            ),
                          if (_fieldConfig.showMinQuantity &&
                              (_fieldConfig.showMaxQuantity ||
                                  _fieldConfig.showQuantityStep))
                            const SizedBox(width: AppSpacing.space3),
                          if (_fieldConfig.showMaxQuantity)
                            Expanded(
                              child: TextFormField(
                                controller: _maxQtyCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Max Quantity (Optional)',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return null;
                                  }
                                  return _positiveValidator(v, 'Max quantity');
                                },
                              ),
                            ),
                          if (_fieldConfig.showMaxQuantity &&
                              _fieldConfig.showQuantityStep)
                            const SizedBox(width: AppSpacing.space3),
                          if (_fieldConfig.showQuantityStep)
                            Expanded(
                              child: TextFormField(
                                controller: _stepQtyCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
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
                    ],
                    const SizedBox(height: AppSpacing.space3),
                    Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Active in Customer Catalogue'),
                        subtitle: const Text(
                          'Inactive products remain preserved for historical orders and recipes.',
                        ),
                        value: _isActive,
                        onChanged: (val) => setState(() => _isActive = val),
                      ),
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
                        FilledButton.icon(
                          onPressed: _isSaving ? null : _save,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_rounded, size: 17),
                          label: Text(
                            _isSaving
                                ? (widget.isEdit ? 'Saving...' : 'Creating...')
                                : (widget.isEdit
                                    ? 'Save & Sync Product'
                                    : widget.isDuplicate
                                        ? 'Create Duplicate Product'
                                        : 'Create Product'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                ],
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
