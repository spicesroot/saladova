import 'package:saladova_core/saladova_core.dart';

class CatalogCategory {
  final String id;
  final String code;
  final String name;
  final String? description;
  final String? imageUrl;
  final int displayOrder;
  final int productCount;
  final String division;
  final List<String> subcategories;

  const CatalogCategory({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.imageUrl,
    this.displayOrder = 0,
    this.productCount = 0,
    this.division = 'FRESH_FOOD',
    this.subcategories = const [],
  });

  factory CatalogCategory.fromJson(Map<String, dynamic> json) {
    final code = json['code']?.toString() ?? '';
    final upper = code.trim().toUpperCase();
    final rawDiv = json['division']?.toString().trim().toUpperCase();
    final division = (rawDiv == 'FRESH_FOOD' || rawDiv == 'NATURAL_PRODUCTS')
        ? rawDiv!
        : (const {
            'VINEGAR',
            'SPICES',
            'SAUCE',
            'OIL',
            'DRESSINGS',
            'SPICES_ROOTS',
            'PANTRY',
            'PANTRY_STORE',
            'NATURAL_PRODUCTS',
          }.contains(upper)
            ? 'NATURAL_PRODUCTS'
            : 'FRESH_FOOD');
    final defaultImg = code == 'SALADS'
        ? 'assets/images/products/salad_avocado_crunch.png'
        : code == 'BEVERAGES'
            ? 'assets/images/categories/cat_healthy_bowls.png'
            : code == 'VINEGAR'
                ? 'assets/images/spices_roots/spices_coconut_vinegar.png'
                : 'assets/images/spices_roots/spices_coconut_sugar.png';

    return CatalogCategory(
      id: json['id']?.toString() ?? '',
      code: code,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      imageUrl: (json['imageUrl'] != null && json['imageUrl'].toString().isNotEmpty)
          ? json['imageUrl'].toString()
          : defaultImg,
      displayOrder: json['displayOrder'] is int ? json['displayOrder'] : 0,
      productCount: json['_count']?['products'] is int ? json['_count']['products'] : 0,
      division: division,
      subcategories: (json['subcategories'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          (code == 'VINEGAR' ? ['Coconut Vinegar', 'Fruit Vinegar', 'Wine Vinegar'] : []),
    );
  }
}

class ProductIngredientItem {
  final String id;
  final String name;
  final String groupKey;
  final int grams;
  final int extraGrams; // Demonstrative additional portion (e.g. +30g)
  final double extraPrice; // Demonstrative additional price for UI demo (e.g. ₹35)
  final String? imagePath; // Asset image path

  const ProductIngredientItem({
    this.id = '',
    required this.name,
    this.groupKey = '',
    required this.grams,
    this.extraGrams = 30,
    this.extraPrice = 30.0,
    this.imagePath,
  });

  String get displayImagePath {
    if (imagePath != null && imagePath!.isNotEmpty) return imagePath!;
    final lower = name.toLowerCase();
    if (lower.contains('spinach')) return 'assets/images/ingredients/ingredient_baby_spinach.webp';
    if (lower.contains('avocado')) return 'assets/images/ingredients/ingredient_hass_avocado.webp';
    if (lower.contains('quinoa')) return 'assets/images/ingredients/ingredient_quinoa.webp';
    if (lower.contains('cucumber')) return 'assets/images/ingredients/ingredient_persian_cucumbers.webp';
    if (lower.contains('tomato')) return 'assets/images/ingredients/ingredient_cherry_tomatoes.webp';
    if (lower.contains('vinaigrette') || lower.contains('dressing')) return 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp';
    return '';
  }
}

enum NaturalSectionType {
  about,
  ingredients,
  storageAndUses,
  benefits,
  nutrition,
  specifications,
  originSourcing,
  certifications,
  shelfLife,
  allergens,
  faqs,
  custom,
}

class NaturalBenefitItem {
  final String text;
  final String? iconName;

  const NaturalBenefitItem({
    required this.text,
    this.iconName,
  });

  factory NaturalBenefitItem.fromJson(Map<String, dynamic> json) {
    return NaturalBenefitItem(
      text: json['text']?.toString() ?? '',
      iconName: json['iconName']?.toString(),
    );
  }
}

class NaturalFaqItem {
  final String question;
  final String answer;

  const NaturalFaqItem({
    required this.question,
    required this.answer,
  });

  factory NaturalFaqItem.fromJson(Map<String, dynamic> json) {
    return NaturalFaqItem(
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
    );
  }
}

/// Future Admin CMS-controlled pack size variant for Natural Products.
/// Supports unit type (g/kg/ml/L), pack price, availability, and default selection.
class NaturalPackSizeOption {
  final String id;
  final String label;
  final double quantityValue;
  final String unit; // 'g', 'kg', 'ml', 'L'
  final int normalizedAmount; // In base grams or millilitres
  final double price;
  final bool isAvailable;
  final bool isDefault;

  const NaturalPackSizeOption({
    required this.id,
    required this.label,
    required this.quantityValue,
    required this.unit,
    required this.normalizedAmount,
    required this.price,
    this.isAvailable = true,
    this.isDefault = false,
  });

  factory NaturalPackSizeOption.fromJson(Map<String, dynamic> json, [int index = 0]) {
    final qty = double.tryParse(json['quantityValue']?.toString() ?? '0') ?? 0;
    final unit = json['unit']?.toString() ?? '';
    final isLargeUnit = unit.toLowerCase() == 'kg' || unit.toLowerCase() == 'l';
    final normalized = json['normalizedAmount'] is int
        ? json['normalizedAmount'] as int
        : (qty * (isLargeUnit ? 1000 : 1)).round();
    final label = json['label']?.toString().trim() ?? '';
    final price = double.tryParse(json['price']?.toString() ?? '0') ?? 0.0;
    final rawId = json['id']?.toString().trim() ?? '';
    final slugLabel = label
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final fallbackId = slugLabel.isNotEmpty
        ? '$slugLabel-$normalized-${price.round()}'
        : 'pack-$index-$normalized-${price.round()}';
    return NaturalPackSizeOption(
      id: rawId.isNotEmpty ? rawId : fallbackId,
      label: label,
      quantityValue: qty,
      unit: unit,
      normalizedAmount: normalized,
      price: price,
      isAvailable: json['isAvailable'] is bool ? json['isAvailable'] as bool : true,
      isDefault: json['isDefault'] is bool ? json['isDefault'] as bool : false,
    );
  }

  /// Parses a list of pack size JSON maps while guaranteeing non-empty, unique IDs.
  static List<NaturalPackSizeOption> parseList(List<dynamic> rawList) {
    final seenIds = <String>{};
    final result = <NaturalPackSizeOption>[];
    final maps = rawList.whereType<Map<String, dynamic>>().toList();
    for (var i = 0; i < maps.length; i++) {
      final opt = NaturalPackSizeOption.fromJson(maps[i], i);
      var uniqueId = opt.id;
      if (uniqueId.isEmpty || seenIds.contains(uniqueId)) {
        uniqueId = '${uniqueId.isEmpty ? "pack" : uniqueId}-$i';
      }
      seenIds.add(uniqueId);
      result.add(
        uniqueId == opt.id
            ? opt
            : NaturalPackSizeOption(
                id: uniqueId,
                label: opt.label,
                quantityValue: opt.quantityValue,
                unit: opt.unit,
                normalizedAmount: opt.normalizedAmount,
                price: opt.price,
                isAvailable: opt.isAvailable,
                isDefault: opt.isDefault,
              ),
      );
    }
    return result;
  }
}

/// Future Admin CMS-controlled section definition for Natural Products.
/// Supports independent headings, ordering, visibility, icons, images, and payloads per product.
class NaturalDetailSection {
  final String id;
  final NaturalSectionType type;
  final String heading;
  final int displayOrder;
  final bool isVisible;
  final String? iconName;
  final String? imageUrl;
  final String? bodyText;
  final List<String> items;
  final List<String> storageInstructions;
  final List<String> usageInstructions;
  final List<NaturalBenefitItem> benefits;
  final Map<String, String> keyValuePairs;
  final List<NaturalFaqItem> faqs;

  const NaturalDetailSection({
    required this.id,
    required this.type,
    required this.heading,
    this.displayOrder = 0,
    this.isVisible = true,
    this.iconName,
    this.imageUrl,
    this.bodyText,
    this.items = const [],
    this.storageInstructions = const [],
    this.usageInstructions = const [],
    this.benefits = const [],
    this.keyValuePairs = const {},
    this.faqs = const [],
  });

  bool get hasContent {
    switch (type) {
      case NaturalSectionType.about:
      case NaturalSectionType.originSourcing:
      case NaturalSectionType.shelfLife:
      case NaturalSectionType.custom:
        return (bodyText != null && bodyText!.trim().isNotEmpty) ||
            items.isNotEmpty ||
            keyValuePairs.isNotEmpty;
      case NaturalSectionType.ingredients:
      case NaturalSectionType.certifications:
      case NaturalSectionType.allergens:
        return items.isNotEmpty;
      case NaturalSectionType.storageAndUses:
        return storageInstructions.isNotEmpty || usageInstructions.isNotEmpty;
      case NaturalSectionType.benefits:
        return benefits.isNotEmpty || items.isNotEmpty;
      case NaturalSectionType.nutrition:
      case NaturalSectionType.specifications:
        return keyValuePairs.isNotEmpty;
      case NaturalSectionType.faqs:
        return faqs.isNotEmpty;
    }
  }

  static NaturalSectionType _parseType(String? raw) {
    switch (raw?.toUpperCase()) {
      case 'ABOUT':
        return NaturalSectionType.about;
      case 'INGREDIENTS':
        return NaturalSectionType.ingredients;
      case 'STORAGE_AND_USES':
        return NaturalSectionType.storageAndUses;
      case 'BENEFITS':
        return NaturalSectionType.benefits;
      case 'NUTRITION':
        return NaturalSectionType.nutrition;
      case 'SPECIFICATIONS':
        return NaturalSectionType.specifications;
      case 'ORIGIN_SOURCING':
        return NaturalSectionType.originSourcing;
      case 'CERTIFICATIONS':
        return NaturalSectionType.certifications;
      case 'SHELF_LIFE':
        return NaturalSectionType.shelfLife;
      case 'ALLERGENS':
        return NaturalSectionType.allergens;
      case 'FAQS':
        return NaturalSectionType.faqs;
      default:
        return NaturalSectionType.custom;
    }
  }

  factory NaturalDetailSection.fromJson(Map<String, dynamic> json) {
    final rawKv = json['keyValuePairs'];
    final kv = <String, String>{};
    if (rawKv is Map) {
      rawKv.forEach((k, v) {
        if (k != null && v != null) kv[k.toString()] = v.toString();
      });
    }

    return NaturalDetailSection(
      id: json['id']?.toString() ?? '',
      type: _parseType(json['type']?.toString()),
      heading: json['heading']?.toString() ?? '',
      displayOrder: json['displayOrder'] is int ? json['displayOrder'] : 0,
      isVisible: json['isVisible'] is bool ? json['isVisible'] : true,
      iconName: json['iconName']?.toString(),
      imageUrl: json['imageUrl']?.toString(),
      bodyText: json['bodyText']?.toString(),
      items: (json['items'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      storageInstructions: (json['storageInstructions'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      usageInstructions: (json['usageInstructions'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      benefits: (json['benefits'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(NaturalBenefitItem.fromJson)
              .toList() ??
          const [],
      keyValuePairs: kv,
      faqs: (json['faqs'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(NaturalFaqItem.fromJson)
              .toList() ??
          const [],
    );
  }
}

class CatalogProduct {
  final String id;
  final String name;
  final String category; // 'SALADS', 'BEVERAGES', 'VINEGAR', 'SPICES', 'READY_SALADS'
  final double price;
  final String portion;
  final String tag;
  final String description;
  final String imagePath;
  final int calories;
  final double protein;
  final double carbs;
  final double fats;
  final double fibre;
  final int totalWeightGrams;
  final List<ProductIngredientItem> ingredientBreakdown;
  final List<String> ingredients;
  final List<String> allergens;
  final bool isSpicesRoots;
  final String dressingPairing;
  final bool isVeg;
  final bool isHighProtein;
  final bool isSpicy;
  final String? naturalCategory; // 'VINEGARS', 'SPICES', 'OILS'
  final bool isFeatured;
  final bool isCustomizable;
  final String? brand;
  final String? shortDescription;
  final List<NaturalDetailSection> naturalSections;
  final List<NaturalPackSizeOption> packSizes;
  final List<String> assignedAddOnIds;
  final String division;
  final ProductConfiguration configuration;

  const CatalogProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.portion,
    required this.tag,
    required this.description,
    required this.imagePath,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    this.fibre = 5.0,
    this.totalWeightGrams = 350,
    this.ingredientBreakdown = const [],
    required this.ingredients,
    required this.allergens,
    this.isSpicesRoots = false,
    this.dressingPairing = 'Spices Roots Prebiotic Vinaigrette',
    this.isVeg = true,
    this.isHighProtein = false,
    this.isSpicy = false,
    this.naturalCategory,
    this.isFeatured = false,
    this.isCustomizable = true,
    this.brand,
    this.shortDescription,
    this.naturalSections = const [],
    this.packSizes = const [],
    this.assignedAddOnIds = const [],
    this.division = 'FRESH_FOOD',
    this.configuration = const ProductConfiguration(),
  });

  bool get isNaturalProduct =>
      division == 'NATURAL_PRODUCTS' ||
      isSpicesRoots ||
      category == 'VINEGAR' ||
      category == 'OIL' ||
      category == 'SAUCE' ||
      category == 'SPICES' ||
      category == 'SPICES_ROOTS' ||
      naturalCategory != null;

  String get effectiveBrand =>
      (brand != null && brand!.trim().isNotEmpty) ? brand!.trim() : 'Spices Roots';

  String get effectiveShortDescription =>
      (shortDescription != null && shortDescription!.trim().isNotEmpty)
          ? shortDescription!.trim()
          : description;

  bool get isLiquidNaturalProduct {
    final pLower = portion.toLowerCase();
    return category == 'VINEGAR' ||
        category == 'OIL' ||
        category == 'SAUCE' ||
        naturalCategory == 'VINEGARS' ||
        naturalCategory == 'OILS' ||
        naturalCategory == 'SAUCE' ||
        pLower.contains('ml') ||
        pLower.contains('litre') ||
        RegExp(r'\b\d+\s*l\b').hasMatch(pLower);
  }

  /// Returns the explicitly configured default pack size option (or the sole
  /// available option when only 1 exists). Returns `null` when multiple options
  /// exist without an explicit default so UI never guesses a default.
  NaturalPackSizeOption? get defaultPackSizeOption {
    final sizes = effectivePackSizes;
    if (sizes.isEmpty) return null;
    final available = sizes.where((s) => s.isAvailable).toList();
    if (available.isEmpty) return null;
    final explicitDefaults = available.where((s) => s.isDefault).toList();
    if (explicitDefaults.length == 1) return explicitDefaults.first;
    if (available.length == 1) return available.first;
    return null;
  }

  /// Formatted Pack Size / Quantity label (e.g. '250 ml', '500 ml', '1 L', '500 g', '1 kg').
  String get defaultPackSizeLabel {
    final opt = defaultPackSizeOption;
    if (opt != null) return opt.label;
    return _formatNaturalPackLabel(portion, isLiquid: isLiquidNaturalProduct);
  }

  static String _formatNaturalPackLabel(String raw, {required bool isLiquid}) {
    final cleaned = raw
        .replaceAll(RegExp(r'\s*portion\b', caseSensitive: false), '')
        .trim();
    if (cleaned.isEmpty) return '';
    final normalized = cleaned.replaceAll(
      RegExp(r'\blitres?\b', caseSensitive: false),
      'L',
    );
    final match = RegExp(r'^(\d+(?:\.\d+)?)\s*(ml|l|g|kg)$', caseSensitive: false)
        .firstMatch(normalized);
    if (match != null) {
      final numVal = double.tryParse(match.group(1)!) ?? 0;
      final unit = match.group(2)!.toLowerCase();
      if (isLiquid && unit == 'ml' && numVal >= 1000 && numVal % 1000 == 0) {
        return '${(numVal / 1000).toStringAsFixed(0)} L';
      }
      if (!isLiquid && unit == 'g' && numVal >= 1000 && numVal % 1000 == 0) {
        return '${(numVal / 1000).toStringAsFixed(0)} kg';
      }
      final displayUnit = unit == 'l' ? 'L' : unit;
      final numStr = numVal == numVal.roundToDouble()
          ? numVal.toInt().toString()
          : numVal.toString();
      return '$numStr $displayUnit';
    }
    return normalized;
  }

  /// Returns configured pack sizes from Admin CMS if available, or temporary UI
  /// pack sizes derived proportionally from existing product pack size and price.
  List<NaturalPackSizeOption> get effectivePackSizes {
    if (packSizes.isNotEmpty) return packSizes;

    // TEMPORARY UI PACK SIZE DERIVATION (proportional to existing product data until Admin CMS configures variants)
    final baseAmount = totalWeightGrams > 0 ? totalWeightGrams : 500;
    final pricePerUnit = price / baseAmount;

    if (isLiquidNaturalProduct) {
      final standardAmounts = <int>[250, 500, if (baseAmount == 750) 750, 1000];
      return standardAmounts.map((amt) {
        final isExactDefault = amt == baseAmount;
        final isLitre = amt >= 1000;
        final qtyVal = isLitre ? amt / 1000.0 : amt.toDouble();
        final unit = isLitre ? 'L' : 'ml';
        final label = isLitre ? '${qtyVal.toStringAsFixed(0)} L' : '$amt ml';
        final computedPrice = isExactDefault ? price : (pricePerUnit * amt).roundToDouble();
        return NaturalPackSizeOption(
          id: '$id-${amt}ml',
          label: label,
          quantityValue: qtyVal,
          unit: unit,
          normalizedAmount: amt,
          price: computedPrice,
          isDefault: isExactDefault,
        );
      }).toList();
    } else {
      final standardAmounts = <int>[250, 500, if (baseAmount != 250 && baseAmount != 500 && baseAmount != 1000) baseAmount, 1000];
      standardAmounts.sort();
      return standardAmounts.map((amt) {
        final isExactDefault = amt == baseAmount;
        final isKg = amt >= 1000;
        final qtyVal = isKg ? amt / 1000.0 : amt.toDouble();
        final unit = isKg ? 'kg' : 'g';
        final label = isKg ? '${qtyVal.toStringAsFixed(0)} kg' : '$amt g';
        final computedPrice = isExactDefault ? price : (pricePerUnit * amt).roundToDouble();
        return NaturalPackSizeOption(
          id: '$id-${amt}g',
          label: label,
          quantityValue: qtyVal,
          unit: unit,
          normalizedAmount: amt,
          price: computedPrice,
          isDefault: isExactDefault,
        );
      }).toList();
    }
  }

  /// Returns ordered, visible, non-empty sections for Natural Products.
  /// Falls back cleanly to existing CatalogProduct fields when CMS sections are not yet configured.
  List<NaturalDetailSection> get effectiveNaturalSections {
    if (naturalSections.isNotEmpty) {
      final list = naturalSections.where((s) => s.isVisible && s.hasContent).toList();
      list.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      return list;
    }

    final fallback = <NaturalDetailSection>[];
    if (description.trim().isNotEmpty) {
      fallback.add(
        NaturalDetailSection(
          id: '$id-about',
          type: NaturalSectionType.about,
          heading: 'About the Product',
          displayOrder: 1,
          bodyText: description,
        ),
      );
    }
    if (ingredients.isNotEmpty) {
      fallback.add(
        NaturalDetailSection(
          id: '$id-ingredients',
          type: NaturalSectionType.ingredients,
          heading: 'Ingredients',
          displayOrder: 2,
          items: ingredients,
        ),
      );
    }
    if (allergens.isNotEmpty) {
      fallback.add(
        NaturalDetailSection(
          id: '$id-allergens',
          type: NaturalSectionType.allergens,
          heading: 'Allergen & Quality Information',
          displayOrder: 6,
          items: allergens,
        ),
      );
    }
    return fallback;
  }

  CatalogProduct copyWith({
    String? id,
    String? name,
    String? category,
    double? price,
    String? portion,
    String? tag,
    String? description,
    String? imagePath,
    int? calories,
    double? protein,
    double? carbs,
    double? fats,
    double? fibre,
    int? totalWeightGrams,
    List<ProductIngredientItem>? ingredientBreakdown,
    List<String>? ingredients,
    List<String>? allergens,
    bool? isSpicesRoots,
    String? dressingPairing,
    bool? isVeg,
    bool? isHighProtein,
    bool? isSpicy,
    String? naturalCategory,
    bool? isFeatured,
    bool? isCustomizable,
    String? brand,
    String? shortDescription,
    List<NaturalDetailSection>? naturalSections,
    List<NaturalPackSizeOption>? packSizes,
  }) {
    return CatalogProduct(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      portion: portion ?? this.portion,
      tag: tag ?? this.tag,
      description: description ?? this.description,
      imagePath: imagePath ?? this.imagePath,
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fats: fats ?? this.fats,
      fibre: fibre ?? this.fibre,
      totalWeightGrams: totalWeightGrams ?? this.totalWeightGrams,
      ingredientBreakdown: ingredientBreakdown ?? this.ingredientBreakdown,
      ingredients: ingredients ?? this.ingredients,
      allergens: allergens ?? this.allergens,
      isSpicesRoots: isSpicesRoots ?? this.isSpicesRoots,
      dressingPairing: dressingPairing ?? this.dressingPairing,
      isVeg: isVeg ?? this.isVeg,
      isHighProtein: isHighProtein ?? this.isHighProtein,
      isSpicy: isSpicy ?? this.isSpicy,
      naturalCategory: naturalCategory ?? this.naturalCategory,
      isFeatured: isFeatured ?? this.isFeatured,
      isCustomizable: isCustomizable ?? this.isCustomizable,
      brand: brand ?? this.brand,
      shortDescription: shortDescription ?? this.shortDescription,
      naturalSections: naturalSections ?? this.naturalSections,
      packSizes: packSizes ?? this.packSizes,
    );
  }

  factory CatalogProduct.fromApiJson(Map<String, dynamic> json) {
    final catCode = json['category'] != null ? (json['category']['code'] ?? 'SALADS') : 'SALADS';
    final rawCatDivision = json['category']?['division']?.toString().trim().toUpperCase();
    final productType = json['productType']?.toString().trim().toUpperCase();
    final price = double.tryParse(json['basePrice']?.toString() ?? '0') ?? 0.0;
    final isSpicesRoots = catCode == 'SPICES_ROOTS' ||
        catCode == 'VINEGAR' ||
        catCode == 'SPICES' ||
        catCode == 'SAUCE' ||
        catCode == 'OIL' ||
        productType == 'SPICES_ROOTS_PRODUCT' ||
        rawCatDivision == 'NATURAL_PRODUCTS' ||
        (json['sku']?.toString().startsWith('SPICES') ?? false);
    final resolvedDivision = (rawCatDivision == 'NATURAL_PRODUCTS' || isSpicesRoots)
        ? 'NATURAL_PRODUCTS'
        : 'FRESH_FOOD';
    final rawQtyNum = num.tryParse(json['baseQuantity']?.toString() ?? '');
    final rawUnitStr = (json['unitOfMeasure']?.toString() ?? '').trim();
    final isLiquidApi = catCode == 'VINEGAR' ||
        catCode == 'OIL' ||
        catCode == 'SAUCE' ||
        (json['sku']?.toString().toUpperCase().contains('VINEGAR') ?? false) ||
        (json['sku']?.toString().toUpperCase().contains('OIL') ?? false) ||
        rawUnitStr.toLowerCase() == 'ml' ||
        rawUnitStr.toLowerCase() == 'l';
    final portion = isSpicesRoots
        ? _formatNaturalPackLabel(
            '${json['baseQuantity'] ?? ''}$rawUnitStr',
            isLiquid: isLiquidApi,
          )
        : '${json['baseQuantity'] ?? ''}$rawUnitStr portion';
    final img = json['imageUrl']?.toString().trim() ?? '';
    
    // Tag and macro defaults or lookups based on SKU
    String tag = 'FRESH HARVEST';
    int calories = 380;
    double protein = 20.0;
    double carbs = 30.0;
    double fats = 12.0;
    double fibre = 5.0;
    int totalWeightGrams = isSpicesRoots && rawQtyNum != null && rawQtyNum > 0
        ? (rawUnitStr.toLowerCase() == 'l' ||
                rawUnitStr.toLowerCase() == 'kg' ||
                rawUnitStr.toLowerCase().startsWith('litre')
            ? (rawQtyNum * 1000).round()
            : rawQtyNum.round())
        : 350;
    List<ProductIngredientItem> ingredientBreakdown = const [];
    List<String> ingredients = ['Organic Farm Greens', 'Fresh Herbs', 'Cold-Pressed Dressing'];
    List<String> allergens = ['Clean Food', 'Nutrient Rich'];
    bool isSpicy = false;

    final sku = json['sku']?.toString() ?? '';
    if (sku == 'SALAD-AVOCADO-CRUNCH') {
      tag = 'HIGH PROTEIN • 26g';
      calories = 395;
      protein = 26.0;
      carbs = 34.0;
      fats = 16.5;
      fibre = 8.5;
      totalWeightGrams = 350;
      ingredientBreakdown = const [
        ProductIngredientItem(
          name: 'Hydroponic Baby Spinach',
          grams: 90,
          extraGrams: 30,
          extraPrice: 25.0,
          imagePath: 'assets/images/ingredients/ingredient_baby_spinach.webp',
        ),
        ProductIngredientItem(
          name: 'Hass Avocado',
          grams: 80,
          extraGrams: 40,
          extraPrice: 65.0,
          imagePath: 'assets/images/ingredients/ingredient_hass_avocado.webp',
        ),
        ProductIngredientItem(
          name: 'Tri-Color Organic Quinoa',
          grams: 60,
          extraGrams: 30,
          extraPrice: 35.0,
          imagePath: 'assets/images/ingredients/ingredient_quinoa.webp',
        ),
        ProductIngredientItem(
          name: 'Persian Cucumbers',
          grams: 45,
          extraGrams: 30,
          extraPrice: 20.0,
          imagePath: 'assets/images/ingredients/ingredient_persian_cucumbers.webp',
        ),
        ProductIngredientItem(
          name: 'Heirloom Cherry Tomatoes',
          grams: 45,
          extraGrams: 30,
          extraPrice: 25.0,
          imagePath: 'assets/images/ingredients/ingredient_cherry_tomatoes.webp',
        ),
        ProductIngredientItem(
          name: 'Raw Coconut Vinaigrette',
          grams: 30,
          extraGrams: 30,
          extraPrice: 30.0,
          imagePath: 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp',
        ),
      ];
      ingredients = ['Hass Avocado', 'Tri-Color Quinoa', 'Baby Spinach', 'Persian Cucumbers', 'Cherry Tomatoes', 'Spices Roots Raw Coconut Vinaigrette'];
      allergens = ['Gluten-Free', 'Dairy-Free', 'Vegan'];
    } else if (sku == 'SALAD-PANEER-PROTEIN') {
      tag = 'BALANCED EATING';
      calories = 440;
      protein = 29.5;
      carbs = 22.0;
      fats = 24.0;
      fibre = 6.2;
      totalWeightGrams = 380;
      ingredientBreakdown = const [
        ProductIngredientItem(name: 'Artisanal Low-Fat Paneer', grams: 120),
        ProductIngredientItem(name: 'Hydroponic Baby Spinach', grams: 90),
        ProductIngredientItem(name: 'Cucumber Ribbons', grams: 60),
        ProductIngredientItem(name: 'Ruby Pomegranate Arils', grams: 45),
        ProductIngredientItem(name: 'Cold-Pressed Herb Lime Dressing', grams: 40),
        ProductIngredientItem(name: 'Roasted Crunchy Walnuts', grams: 25),
      ];
      ingredients = ['Low-Fat Artisanal Paneer', 'Baby Spinach', 'Roasted Walnuts', 'Ruby Pomegranate', 'Cucumber Ribbons', 'Cold-Pressed Herb Lime Dressing'];
      allergens = ['Contains Dairy', 'Contains Tree Nuts (Walnuts)', 'Gluten-Free'];
    } else if (sku == 'BOWL-SMOKED-TOFU-TERIYAKI') {
      tag = 'PLANT POWERED';
      calories = 465;
      protein = 28.0;
      carbs = 52.0;
      fats = 14.5;
      fibre = 9.4;
      totalWeightGrams = 400;
      isSpicy = true;
      ingredientBreakdown = const [
        ProductIngredientItem(name: 'Smoked Organic Tofu', grams: 110),
        ProductIngredientItem(name: 'Steamed Nutty Brown Rice', grams: 90),
        ProductIngredientItem(name: 'Crisp Edamame Pods', grams: 70),
        ProductIngredientItem(name: 'Shredded Purple Cabbage', grams: 60),
        ProductIngredientItem(name: 'Spices Roots Teriyaki Glaze', grams: 45),
        ProductIngredientItem(name: 'Toasted Sesame Seeds', grams: 25),
      ];
      ingredients = ['Smoked Organic Tofu', 'Brown Rice', 'Steamed Edamame', 'Purple Cabbage', 'Toasted Sesame Seeds', 'Spices Roots Low-GI Teriyaki Glaze'];
      allergens = ['Contains Soy', 'Contains Sesame', '100% Vegan'];
    } else if (sku == 'MEAL-MEDITERRANEAN-HARVEST') {
      tag = 'CHEF SIGNATURE';
      calories = 480;
      protein = 34.0;
      carbs = 46.0;
      fats = 15.0;
      fibre = 7.8;
      totalWeightGrams = 420;
      ingredientBreakdown = const [
        ProductIngredientItem(name: 'Herb Protein Steak', grams: 130),
        ProductIngredientItem(name: 'Wild Black Rice', grams: 90),
        ProductIngredientItem(name: 'Charred Tenderstem Broccoli', grams: 70),
        ProductIngredientItem(name: 'Grilled Asparagus Spears', grams: 50),
        ProductIngredientItem(name: 'Lemon Herb Emulsion', grams: 45),
        ProductIngredientItem(name: 'Glazed Baby Carrots', grams: 35),
      ];
      ingredients = ['Herb Protein Steak', 'Tenderstem Broccoli', 'Grilled Asparagus', 'Wild Black Rice', 'Glazed Baby Carrots', 'Lemon Herb Emulsion'];
      allergens = ['High Protein', 'Gluten-Free', 'Nut-Free'];
    }

    String? brand = json['brand']?.toString();
    String? shortDescription = json['shortDescription']?.toString();
    List<NaturalDetailSection> naturalSections = (json['naturalSections'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map(NaturalDetailSection.fromJson)
            .toList() ??
        const [];

    if (sku.contains('VINEGAR') && naturalSections.isEmpty) {
      calories = 12;
      protein = 0.2;
      carbs = 2.1;
      fats = 0.0;
      fibre = 0.0;
      totalWeightGrams = 500;
      final isCoconutVinegar = sku.contains('COCONUT') ||
          (json['name']?.toString().toLowerCase().contains('coconut') ?? false);
      if (isCoconutVinegar) {
        tag = 'RAW WITH MOTHER';
        brand ??= 'Merkera';
        shortDescription ??= '100% natural fermented coconut water vinegar with a fruity flavour.';
        ingredients = ['Coconut Water From Mature Coconut.'];
        allergens = const [];
        naturalSections = CatalogData.merkeraCoconutVinegarSections;
      } else {
        tag = 'PARENT BRAND PREBIOTIC';
        ingredients = ['100% Fermented Organic Coconut Water & Sap'];
        allergens = ['100% Pure', 'Unpasteurized', 'Prebiotic'];
      }
    } else if (sku.contains('SUGAR')) {
      tag = 'PARENT BRAND RAW PANTRY';
      calories = 380;
      protein = 1.1;
      carbs = 93.0;
      fats = 0.1;
      fibre = 0.5;
      totalWeightGrams = 1000;
      ingredients = ['100% Evaporated Organic Coconut Blossom Nectar'];
      allergens = ['Low GI (35)', 'Unrefined', 'Non-GMO'];
    } else if (sku.contains('BEV')) {
      tag = 'RAW PREBIOTIC';
      calories = 45;
      protein = 0.5;
      carbs = 8.0;
      fats = 0.0;
      fibre = 1.2;
      totalWeightGrams = 300;
      ingredients = ['Wild Botanicals', 'Organic Cold-Pressed Greens', 'Raw Cultured Ferment'];
      allergens = ['100% Vegan', 'Gluten-Free', 'No Added Sugar'];
    }

    final isVeg = json['isVeg'] != null
        ? json['isVeg'] == true
        : (!sku.contains('MEDITERRANEAN') &&
            !sku.contains('CHICKEN') &&
            !(json['name']?.toString().toLowerCase().contains('chicken') ?? false));
    final isFeatured = json['isFeatured'] != null
        ? json['isFeatured'] == true
        : (sku == 'SALAD-AVOCADO-CRUNCH' ||
            sku == 'SALAD-PANEER-PROTEIN' ||
            sku == 'BOWL-SMOKED-TOFU-TERIYAKI');
    final isCustomizable = json['isCustomizable'] != null
        ? json['isCustomizable'] == true
        : (catCode == 'SALADS' ||
            catCode == 'READY_SALADS' ||
            catCode == 'HEALTHY_BOWLS' ||
            catCode == 'SANDWICHES');

    // Override hardcoded fallbacks with live Admin-managed DB values when present
    final meta = json['metadataJson'] is Map<String, dynamic>
        ? json['metadataJson'] as Map<String, dynamic>
        : const <String, dynamic>{};

    if (json['calories'] != null) {
      calories = (json['calories'] as num).toInt();
    }
    if (json['protein'] != null) {
      protein = double.tryParse(json['protein'].toString()) ?? protein;
    }
    if (json['carbs'] != null) {
      carbs = double.tryParse(json['carbs'].toString()) ?? carbs;
    }
    if (json['fats'] != null) {
      fats = double.tryParse(json['fats'].toString()) ?? fats;
    }
    if (json['fibre'] != null) {
      fibre = double.tryParse(json['fibre'].toString()) ?? fibre;
    }
    if (json['totalWeightGrams'] != null) {
      totalWeightGrams = (json['totalWeightGrams'] as num).toInt();
    }
    if (json['tag'] != null && json['tag'].toString().trim().isNotEmpty) {
      tag = json['tag'].toString().trim();
    }
    if (json['brand'] != null && json['brand'].toString().trim().isNotEmpty) {
      brand = json['brand'].toString().trim();
    }
    if (json['shortDescription'] != null &&
        json['shortDescription'].toString().trim().isNotEmpty) {
      shortDescription = json['shortDescription'].toString().trim();
    }
    final resolvedPortion = (json['portionLabel'] != null &&
            json['portionLabel'].toString().trim().isNotEmpty)
        ? json['portionLabel'].toString().trim()
        : portion;
    if (json['isSpicy'] != null) {
      isSpicy = json['isSpicy'] == true;
    }

    final metaAllergens = meta['allergens'];
    if (metaAllergens is List && metaAllergens.isNotEmpty) {
      allergens = metaAllergens.map((e) => e.toString()).toList();
    }

    final metaBreakdown = meta['ingredientBreakdown'];
    if (metaBreakdown is List && metaBreakdown.isNotEmpty) {
      final parsedBreakdown = <ProductIngredientItem>[];
      for (final raw in metaBreakdown) {
        if (raw is Map<String, dynamic> && raw['isVisible'] != false) {
          final name = (raw['name'] ?? '').toString().trim();
          if (name.isEmpty) continue;
          parsedBreakdown.add(
            ProductIngredientItem(
              id: (raw['libraryId'] ?? raw['id'] ?? '').toString(),
              name: name,
              groupKey: (raw['groupKey'] ?? '').toString().trim().toUpperCase(),
              grams: (raw['grams'] as num?)?.toInt() ?? 0,
              extraGrams: (raw['extraGrams'] as num?)?.toInt() ?? 0,
              extraPrice: (raw['extraPrice'] as num?)?.toDouble() ?? 0.0,
              imagePath: raw['imagePath']?.toString(),
            ),
          );
        }
      }
      if (parsedBreakdown.isNotEmpty) {
        ingredientBreakdown = parsedBreakdown;
        ingredients = parsedBreakdown.map((e) => e.name).toList();
      }
    }

    final metaPackSizes = meta['packSizes'];
    final parsedPackSizes = (json['packSizes'] is List)
        ? NaturalPackSizeOption.parseList(json['packSizes'] as List<dynamic>)
        : (metaPackSizes is List
            ? NaturalPackSizeOption.parseList(metaPackSizes)
            : const <NaturalPackSizeOption>[]);

    final dbNaturalCategory = json['naturalCategory']?.toString().trim();
    final resolvedNaturalCategory =
        (dbNaturalCategory != null && dbNaturalCategory.isNotEmpty)
            ? dbNaturalCategory
            : ((isSpicesRoots ||
                    catCode == 'SPICES_ROOTS' ||
                    catCode == 'VINEGAR' ||
                    catCode == 'SPICES' ||
                    catCode == 'OIL' ||
                    catCode == 'SAUCE')
                ? (sku.contains('VINEGAR') || catCode == 'VINEGAR'
                    ? 'VINEGARS'
                    : (sku.contains('OIL') || catCode == 'OIL'
                        ? 'OILS'
                        : (catCode == 'SAUCE' ? 'SAUCE' : 'SPICES')))
                : null);

    final metaAssignedAddOns = meta['assignedAddOnIds'];
    final parsedAssignedAddOnIds = metaAssignedAddOns is List
        ? metaAssignedAddOns.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];

    return CatalogProduct(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: catCode,
      price: price,
      portion: resolvedPortion,
      tag: tag,
      description: json['description']?.toString() ?? '',
      imagePath: img,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fats: fats,
      fibre: fibre,
      totalWeightGrams: totalWeightGrams,
      ingredientBreakdown: ingredientBreakdown,
      ingredients: ingredients,
      allergens: allergens,
      isSpicesRoots: isSpicesRoots,
      dressingPairing: meta['dressingPairing']?.toString() ??
          'Spices Roots Prebiotic Vinaigrette',
      isVeg: isVeg,
      isHighProtein: json['isHighProtein'] != null
          ? json['isHighProtein'] == true
          : protein >= 25.0,
      isSpicy: isSpicy,
      naturalCategory: resolvedNaturalCategory,
      isFeatured: isFeatured,
      isCustomizable: isCustomizable,
      brand: brand,
      shortDescription: shortDescription,
      naturalSections: naturalSections,
      packSizes: parsedPackSizes,
      assignedAddOnIds: parsedAssignedAddOnIds,
      division: resolvedDivision,
      configuration: ProductConfiguration.fromMetadataJson(meta),
    );
  }
}

class CatalogData {
  static const List<NaturalDetailSection> merkeraCoconutVinegarSections = [
    NaturalDetailSection(
      id: 'merkera-about',
      type: NaturalSectionType.about,
      heading: 'About the Product',
      displayOrder: 1,
      iconName: 'info',
      bodyText:
          'Merkera Coconut Vinegar is 100% natural, made by fermenting coconut water from mature coconuts. It retains a fruity flavour. It is sourced from the coconut water of 10 coconuts in a neat and clean environment. It contains no preservatives or artificial flavourings. It is a popular acidic condiment in Southeast Asia and some regions of India.',
    ),
    NaturalDetailSection(
      id: 'merkera-ingredients',
      type: NaturalSectionType.ingredients,
      heading: 'Ingredients',
      displayOrder: 2,
      iconName: 'eco',
      items: ['Coconut Water From Mature Coconut.'],
    ),
    NaturalDetailSection(
      id: 'merkera-storage-uses',
      type: NaturalSectionType.storageAndUses,
      heading: 'Storage & Uses',
      displayOrder: 3,
      iconName: 'inventory',
      storageInstructions: [
        'Store in a cool and dry place.',
        'Store away from sunlight.',
      ],
      usageInstructions: [
        'Used as a condiment in soups and snacks.',
      ],
    ),
    NaturalDetailSection(
      id: 'merkera-benefits',
      type: NaturalSectionType.benefits,
      heading: 'Benefits',
      displayOrder: 4,
      iconName: 'benefits',
      benefits: [
        NaturalBenefitItem(text: '100% Natural.', iconName: 'eco'),
        NaturalBenefitItem(text: 'Made from quality coconuts.', iconName: 'verified'),
      ],
    ),
  ];

  static const List<CatalogProduct> sampleProducts = [
    CatalogProduct(
      id: 'prod-001',
      name: 'Avocado Zest & Quinoa Crunch',
      category: 'SALADS',
      price: 349.0,
      portion: '350g portion',
      tag: 'HIGH PROTEIN • 26g',
      description: 'Hass avocado fans, tri-color organic quinoa, crisp Persian cucumbers, heirloom cherry tomatoes and baby spinach with Spices Roots cold-pressed vinaigrette.',
      imagePath: 'assets/images/products/salad_avocado_zest_gourmet.png',
      calories: 395,
      protein: 26.0,
      carbs: 34.0,
      fats: 16.5,
      fibre: 8.5,
      totalWeightGrams: 350,
      ingredientBreakdown: const [
        ProductIngredientItem(
          name: 'Hydroponic Baby Spinach',
          grams: 90,
          extraGrams: 30,
          extraPrice: 25.0,
          imagePath: 'assets/images/ingredients/ingredient_baby_spinach.webp',
        ),
        ProductIngredientItem(
          name: 'Hass Avocado',
          grams: 80,
          extraGrams: 40,
          extraPrice: 65.0,
          imagePath: 'assets/images/ingredients/ingredient_hass_avocado.webp',
        ),
        ProductIngredientItem(
          name: 'Tri-Color Organic Quinoa',
          grams: 60,
          extraGrams: 30,
          extraPrice: 35.0,
          imagePath: 'assets/images/ingredients/ingredient_quinoa.webp',
        ),
        ProductIngredientItem(
          name: 'Persian Cucumbers',
          grams: 45,
          extraGrams: 30,
          extraPrice: 20.0,
          imagePath: 'assets/images/ingredients/ingredient_persian_cucumbers.webp',
        ),
        ProductIngredientItem(
          name: 'Heirloom Cherry Tomatoes',
          grams: 45,
          extraGrams: 30,
          extraPrice: 25.0,
          imagePath: 'assets/images/ingredients/ingredient_cherry_tomatoes.webp',
        ),
        ProductIngredientItem(
          name: 'Raw Coconut Vinaigrette',
          grams: 30,
          extraGrams: 30,
          extraPrice: 30.0,
          imagePath: 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp',
        ),
      ],
      ingredients: ['Hass Avocado', 'Tri-Color Quinoa', 'Baby Spinach', 'Persian Cucumbers', 'Cherry Tomatoes', 'Spices Roots Raw Coconut Vinaigrette'],
      allergens: ['Gluten-Free', 'Dairy-Free', 'Vegan'],
      dressingPairing: 'Spices Roots Raw Prebiotic Coconut Vinaigrette',
      isVeg: true,
      isHighProtein: true,
      isSpicy: false,
      isFeatured: true,
      isCustomizable: true,
    ),
    CatalogProduct(
      id: 'prod-002',
      name: 'Herb Grilled Paneer Protein Feast',
      category: 'SALADS',
      price: 369.0,
      portion: '380g portion',
      tag: 'BALANCED EATING',
      description: 'Golden grill-marked artisanal paneer cubes, roasted crunchy walnuts, tender baby spinach, cucumber ribbons, and ruby pomegranate arils with fresh lime infusion.',
      imagePath: 'assets/images/products/salad_paneer_protein_feast.png',
      calories: 440,
      protein: 29.5,
      carbs: 22.0,
      fats: 24.0,
      fibre: 6.2,
      totalWeightGrams: 380,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Artisanal Low-Fat Paneer', grams: 120),
        ProductIngredientItem(name: 'Hydroponic Baby Spinach', grams: 90),
        ProductIngredientItem(name: 'Cucumber Ribbons', grams: 60),
        ProductIngredientItem(name: 'Ruby Pomegranate Arils', grams: 45),
        ProductIngredientItem(name: 'Cold-Pressed Herb Lime Dressing', grams: 40),
        ProductIngredientItem(name: 'Roasted Crunchy Walnuts', grams: 25),
      ],
      ingredients: ['Low-Fat Artisanal Paneer', 'Baby Spinach', 'Roasted Walnuts', 'Ruby Pomegranate', 'Cucumber Ribbons', 'Cold-Pressed Herb Lime Dressing'],
      allergens: ['Contains Dairy', 'Contains Tree Nuts (Walnuts)', 'Gluten-Free'],
      dressingPairing: 'Cold-Pressed Herb & Lime Dressing',
      isVeg: true,
      isHighProtein: true,
      isSpicy: false,
      isFeatured: true,
      isCustomizable: true,
    ),
    CatalogProduct(
      id: 'prod-003',
      name: 'Smoked Tofu Teriyaki Warm Bowl',
      category: 'SALADS',
      price: 389.0,
      portion: '400g portion',
      tag: 'PLANT POWERED',
      description: 'Glazed smoked organic non-GMO tofu, warm nutty brown rice, steamed bright green edamame, shredded purple cabbage, and toasted sesame seeds.',
      imagePath: 'assets/images/products/bowl_smoked_tofu_teriyaki.png',
      calories: 465,
      protein: 28.0,
      carbs: 52.0,
      fats: 14.5,
      fibre: 9.4,
      totalWeightGrams: 400,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Smoked Organic Tofu', grams: 110),
        ProductIngredientItem(name: 'Steamed Nutty Brown Rice', grams: 90),
        ProductIngredientItem(name: 'Crisp Edamame Pods', grams: 70),
        ProductIngredientItem(name: 'Shredded Purple Cabbage', grams: 60),
        ProductIngredientItem(name: 'Spices Roots Teriyaki Glaze', grams: 45),
        ProductIngredientItem(name: 'Toasted Sesame Seeds', grams: 25),
      ],
      ingredients: ['Smoked Organic Tofu', 'Brown Rice', 'Steamed Edamame', 'Purple Cabbage', 'Toasted Sesame Seeds', 'Spices Roots Low-GI Teriyaki Glaze'],
      allergens: ['Contains Soy', 'Contains Sesame', '100% Vegan'],
      dressingPairing: 'Spices Roots Coconut Sugar Teriyaki Glaze',
      isVeg: true,
      isHighProtein: true,
      isSpicy: true,
      isFeatured: true,
      isCustomizable: true,
    ),
    CatalogProduct(
      id: 'prod-004',
      name: 'Chef Mediterranean Harvest Plate',
      category: 'SALADS',
      price: 429.0,
      portion: '420g portion',
      tag: 'CHEF SIGNATURE',
      description: 'Artisanal grilled herb protein steak, charred tenderstem broccoli, grilled asparagus spears, honey-glazed baby carrots, and wild black rice.',
      imagePath: 'assets/images/products/salad_mediterranean_harvest.png',
      calories: 480,
      protein: 34.0,
      carbs: 46.0,
      fats: 15.0,
      fibre: 7.8,
      totalWeightGrams: 420,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Herb Protein Steak', grams: 130),
        ProductIngredientItem(name: 'Wild Black Rice', grams: 90),
        ProductIngredientItem(name: 'Charred Tenderstem Broccoli', grams: 70),
        ProductIngredientItem(name: 'Grilled Asparagus Spears', grams: 50),
        ProductIngredientItem(name: 'Lemon Herb Emulsion', grams: 45),
        ProductIngredientItem(name: 'Glazed Baby Carrots', grams: 35),
      ],
      ingredients: ['Herb Protein Steak', 'Tenderstem Broccoli', 'Grilled Asparagus', 'Wild Black Rice', 'Glazed Baby Carrots', 'Lemon Herb Emulsion'],
      allergens: ['High Protein', 'Gluten-Free', 'Nut-Free'],
      dressingPairing: 'Cold-Pressed Herb Emulsion',
      isVeg: false,
      isHighProtein: true,
      isSpicy: false,
      isFeatured: false,
      isCustomizable: true,
    ),
    CatalogProduct(
      id: 'prod-bev-001',
      name: 'Cold-Pressed Green Glow Elixir',
      category: 'BEVERAGES',
      price: 180.0,
      portion: '300 ml',
      tag: 'RAW COLD-PRESSED',
      description: 'Living cold-pressed celery, crisp Persian cucumber, hydroponic baby spinach, green apple, fresh ginger root, and lemon zest.',
      imagePath: 'assets/images/categories/beverages.jpg',
      calories: 95,
      protein: 3.5,
      carbs: 18.0,
      fats: 0.5,
      fibre: 4.2,
      totalWeightGrams: 300,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Cold-Pressed Celery & Cucumber', grams: 140),
        ProductIngredientItem(name: 'Baby Spinach Juice', grams: 70),
        ProductIngredientItem(name: 'Granny Smith Green Apple', grams: 60),
        ProductIngredientItem(name: 'Fresh Ginger & Lemon', grams: 30),
      ],
      ingredients: ['Organic Celery', 'Persian Cucumber', 'Baby Spinach', 'Green Apple', 'Fresh Ginger', 'Lemon Juice'],
      allergens: ['Raw Vegan', 'Gluten-Free', 'No Added Sugar'],
      isVeg: true,
      isCustomizable: false,
    ),
    CatalogProduct(
      id: 'prod-bev-002',
      name: 'Prebiotic Berry Hibiscus Tonic',
      category: 'BEVERAGES',
      price: 195.0,
      portion: '300 ml',
      tag: 'LIVING PREBIOTIC',
      description: 'Slow-brewed wild organic hibiscus flowers, cold-pressed strawberries, crushed ruby pomegranate, and living prebiotic cultures.',
      imagePath: 'assets/images/categories/beverages.jpg',
      calories: 80,
      protein: 1.5,
      carbs: 16.0,
      fats: 0.2,
      fibre: 3.0,
      totalWeightGrams: 300,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Brewed Wild Hibiscus Infusion', grams: 150),
        ProductIngredientItem(name: 'Cold-Pressed Strawberry Puree', grams: 80),
        ProductIngredientItem(name: 'Pomegranate Juice & Prebiotics', grams: 70),
      ],
      ingredients: ['Wild Hibiscus Flowers', 'Organic Strawberries', 'Ruby Pomegranate', 'Living Prebiotic Cultures'],
      allergens: ['Raw Vegan', 'Gluten-Free', 'Antioxidant Rich'],
      isVeg: true,
      isCustomizable: false,
    ),
    CatalogProduct(
      id: 'prod-snd-001',
      name: 'Avocado & Hummus Sourdough Club',
      category: 'SANDWICHES',
      price: 299.0,
      portion: '320g portion',
      tag: 'HIGH FIBRE • 18g PROT',
      description: 'Artisanal toasted wholewheat sourdough, creamy spiced chickpea hummus, Hass avocado slices, pickled shallots, and crisp hydroponic greens.',
      imagePath: 'assets/images/categories/cat_healthy_bowls.png',
      calories: 420,
      protein: 18.5,
      carbs: 48.0,
      fats: 16.0,
      fibre: 9.5,
      totalWeightGrams: 320,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Artisan Wholewheat Sourdough', grams: 120),
        ProductIngredientItem(name: 'Spiced Chickpea Hummus', grams: 80),
        ProductIngredientItem(name: 'Fresh Hass Avocado Slices', grams: 60),
        ProductIngredientItem(name: 'Pickled Shallots & Greens', grams: 60),
      ],
      ingredients: ['Artisan Sourdough', 'Spiced Hummus', 'Hass Avocado', 'Pickled Shallots', 'Hydroponic Greens'],
      allergens: ['Contains Wheat/Gluten', 'Vegan', 'Dairy-Free'],
      isVeg: true,
      isHighProtein: false,
      isCustomizable: true,
    ),
    CatalogProduct(
      id: 'prod-snd-002',
      name: 'Grilled Herb Paneer Pesto Panini',
      category: 'SANDWICHES',
      price: 329.0,
      portion: '340g portion',
      tag: 'PROTEIN RICH • 24g',
      description: 'Low-fat artisanal grilled paneer steak, cold-pressed basil walnut pesto, roasted sweet bell peppers, and melted low-fat mozzarella in multigrain panini.',
      imagePath: 'assets/images/categories/cat_healthy_bowls.png',
      calories: 470,
      protein: 24.0,
      carbs: 42.0,
      fats: 21.0,
      fibre: 7.0,
      totalWeightGrams: 340,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Multigrain Artisan Panini', grams: 120),
        ProductIngredientItem(name: 'Herb Grilled Low-Fat Paneer', grams: 100),
        ProductIngredientItem(name: 'Cold-Pressed Basil Walnut Pesto', grams: 60),
        ProductIngredientItem(name: 'Roasted Sweet Peppers & Mozzarella', grams: 60),
      ],
      ingredients: ['Multigrain Panini', 'Low-Fat Paneer', 'Fresh Basil Pesto', 'Roasted Peppers', 'Low-Fat Mozzarella'],
      allergens: ['Contains Dairy', 'Contains Tree Nuts (Walnuts)', 'Contains Gluten'],
      isVeg: true,
      isHighProtein: true,
      isCustomizable: true,
    ),
    CatalogProduct(
      id: 'prod-005',
      name: 'Natural Coconut Vinegar',
      brand: 'Merkera',
      category: 'VINEGAR',
      price: 280.0,
      portion: '500 ml',
      tag: 'RAW WITH MOTHER',
      shortDescription: '100% natural fermented coconut water vinegar with a fruity flavour.',
      description: 'Small-batch 100% naturally fermented raw organic coconut sap vinegar with the Mother culture. Rich in prebiotic amino acids.',
      imagePath: 'assets/images/products/natural_coconut_vinegar.png',
      calories: 12,
      protein: 0.2,
      carbs: 2.1,
      fats: 0.0,
      fibre: 0.0,
      totalWeightGrams: 500,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Coconut Water From Mature Coconut.', grams: 500),
      ],
      ingredients: ['Coconut Water From Mature Coconut.'],
      allergens: const [],
      isSpicesRoots: true,
      isVeg: true,
      naturalCategory: 'VINEGARS',
      isFeatured: false,
      isCustomizable: false,
      naturalSections: merkeraCoconutVinegarSections,
    ),
    CatalogProduct(
      id: 'prod-007',
      name: 'Natural Rice Vinegar',
      category: 'VINEGAR',
      price: 390.0,
      portion: '1 Litre',
      tag: 'SLOW-BREWED ARTISANAL',
      description: 'Traditional slow-brewed organic brown rice vinegar with gentle natural acidity and subtle umami depth. Ideal for dressings and marinades.',
      imagePath: 'assets/images/products/natural_rice_vinegar.png',
      calories: 18,
      protein: 0.3,
      carbs: 4.0,
      fats: 0.0,
      fibre: 0.0,
      totalWeightGrams: 1000,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Slow-Brewed Brown Rice Ferment', grams: 1000),
      ],
      ingredients: ['100% Fermented Organic Brown Rice', 'Pure Mountain Spring Water'],
      allergens: ['100% Natural', 'Gluten-Free', 'Preservative-Free'],
      isSpicesRoots: true,
      isVeg: true,
      naturalCategory: 'VINEGARS',
      isFeatured: false,
      isCustomizable: false,
    ),
    CatalogProduct(
      id: 'prod-008',
      name: 'Natural Wine Vinegar',
      category: 'VINEGAR',
      price: 340.0,
      portion: '750 ml',
      tag: 'AGED IN OAK CASKS',
      description: 'Naturally fermented and oak-aged artisanal red wine vinegar. Imparts robust, fruity complexity to gourmet salads and artisan reductions.',
      imagePath: 'assets/images/products/natural_wine_vinegar.png',
      calories: 16,
      protein: 0.1,
      carbs: 3.2,
      fats: 0.0,
      fibre: 0.0,
      totalWeightGrams: 750,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Oak-Aged Red Wine Ferment', grams: 750),
      ],
      ingredients: ['Naturally Aged Fermented Red Wine Grapes', 'Active Living Acetobacter'],
      allergens: ['Sulfite-Free', 'Unpasteurized', 'Raw'],
      isSpicesRoots: true,
      isVeg: true,
      naturalCategory: 'VINEGARS',
      isFeatured: false,
      isCustomizable: false,
    ),
    CatalogProduct(
      id: 'prod-009',
      name: 'Natural Coconut Oil',
      category: 'OIL',
      price: 520.0,
      portion: '1 Litre',
      tag: 'EXTRA VIRGIN COLD-PRESSED',
      description: 'Pure cold-pressed virgin coconut oil extracted from fresh coconut milk without chemical refining, bleaching or deodorizing. Rich in MCTs.',
      imagePath: 'assets/images/products/natural_coconut_oil.png',
      calories: 860,
      protein: 0.0,
      carbs: 0.0,
      fats: 100.0,
      fibre: 0.0,
      totalWeightGrams: 1000,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Cold-Pressed Raw Coconut Oil', grams: 1000),
      ],
      ingredients: ['100% Pure Extra Virgin Cold-Pressed Coconut Oil'],
      allergens: ['Unrefined', 'Non-Hydrogenated', 'Keto-Friendly'],
      isSpicesRoots: true,
      isVeg: true,
      naturalCategory: 'OILS',
      isFeatured: false,
      isCustomizable: false,
    ),
    CatalogProduct(
      id: 'prod-010',
      name: 'Natural Savory Prebiotic Sauce',
      category: 'SAUCE',
      price: 260.0,
      portion: '250 ml',
      tag: 'PREBIOTIC LOW-GI',
      description: 'Artisanal nutrient-dense savory glaze and dipping sauce made with fermented coconut nectar aminos, garlic, cold-pressed oils, and sea salt.',
      imagePath: 'assets/images/products/natural_sauces.png',
      calories: 75,
      protein: 1.8,
      carbs: 14.0,
      fats: 2.2,
      fibre: 1.0,
      totalWeightGrams: 250,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Fermented Coconut Aminos & Herbs', grams: 250),
      ],
      ingredients: ['Fermented Organic Coconut Aminos', 'Cold-Pressed Virgin Oil', 'Sun-Dried Garlic', 'Sea Salt'],
      allergens: ['Soy-Free', 'Gluten-Free', '100% Plant-Based'],
      isSpicesRoots: true,
      isVeg: true,
      naturalCategory: 'SAUCE',
      isFeatured: false,
      isCustomizable: false,
    ),
    CatalogProduct(
      id: 'prod-006',
      name: 'Organic Coconut Sugar',
      category: 'SPICES',
      price: 420.0,
      portion: '1 kg',
      tag: 'LOW-GI RAW PANTRY',
      description: 'Unrefined single-origin coconut flower blossom nectar crystals with low Glycemic Index (GI 35). Pure rich caramel aroma.',
      imagePath: 'assets/images/spices_roots/spices_coconut_sugar.png',
      calories: 380,
      protein: 1.1,
      carbs: 93.0,
      fats: 0.1,
      fibre: 0.5,
      totalWeightGrams: 1000,
      ingredientBreakdown: [
        ProductIngredientItem(name: 'Evaporated Coconut Blossom Nectar', grams: 1000),
      ],
      ingredients: ['100% Evaporated Organic Coconut Blossom Nectar'],
      allergens: ['Low GI (35)', 'Unrefined', 'Non-GMO'],
      isSpicesRoots: true,
      isVeg: true,
      naturalCategory: 'SPICES',
      isFeatured: false,
      isCustomizable: false,
    ),
  ];
}
