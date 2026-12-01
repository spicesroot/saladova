import 'package:flutter/foundation.dart';
import 'package:saladova_core/saladova_core.dart';

class ByosRemoteCategory {
  final String id;
  final String key;
  final String label;
  final String description;
  final String thumbImage;
  final bool isMandatory;
  final int minSelections;
  final int maxSelections;

  const ByosRemoteCategory({
    required this.id,
    required this.key,
    required this.label,
    required this.description,
    required this.thumbImage,
    required this.isMandatory,
    required this.minSelections,
    required this.maxSelections,
  });
}

class ByosRemoteIngredient {
  final String id;
  final String name;
  final String categoryKey;
  final String unitOfMeasure;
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

  const ByosRemoteIngredient({
    required this.id,
    required this.name,
    required this.categoryKey,
    required this.unitOfMeasure,
    required this.grams,
    required this.extraPrice,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.fibre,
    required this.isInStock,
    required this.maxPortions,
    required this.imagePath,
  });
}

class ByosRemoteConfigData {
  final double baseSaladPrice;
  final List<ByosRemoteCategory> categories;
  final List<ByosRemoteIngredient> ingredients;

  const ByosRemoteConfigData({
    required this.baseSaladPrice,
    required this.categories,
    required this.ingredients,
  });
}

class ByosRemoteLoader {
  static const ByosRemoteConfigData defaultConfig = ByosRemoteConfigData(
    baseSaladPrice: 249.0,
    categories: [
      ByosRemoteCategory(
        id: 'byos-cat-base',
        key: 'BASE_GREENS',
        label: 'Base Greens',
        description: 'Select 1–2 fresh organic leafy greens.',
        thumbImage: 'assets/images/ingredients/ingredient_baby_spinach.webp',
        isMandatory: true,
        minSelections: 1,
        maxSelections: 2,
      ),
      ByosRemoteCategory(
        id: 'byos-cat-protein',
        key: 'PROTEIN',
        label: 'High Protein Choice',
        description: 'Select 1–2 plant or artisanal protein portions.',
        thumbImage: 'assets/images/ingredients/addon_cottage_cheese.webp',
        isMandatory: true,
        minSelections: 1,
        maxSelections: 2,
      ),
      ByosRemoteCategory(
        id: 'byos-cat-dressing',
        key: 'DRESSING',
        label: 'Spices Roots Dressing',
        description: 'Select 1 cold-pressed dressing.',
        thumbImage: 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp',
        isMandatory: true,
        minSelections: 1,
        maxSelections: 1,
      ),
    ],
    ingredients: [
      ByosRemoteIngredient(
        id: 'byos-ing-spinach',
        name: 'Baby Spinach Leaves',
        categoryKey: 'BASE_GREENS',
        unitOfMeasure: 'g',
        grams: 60,
        extraPrice: 0.0,
        calories: 14,
        protein: 1.7,
        carbs: 2.2,
        fats: 0.2,
        fibre: 1.3,
        isInStock: true,
        maxPortions: 2,
        imagePath: 'assets/images/ingredients/ingredient_baby_spinach.webp',
      ),
      ByosRemoteIngredient(
        id: 'byos-ing-romaine',
        name: 'Crisp Romaine Lettuce',
        categoryKey: 'BASE_GREENS',
        unitOfMeasure: 'g',
        grams: 80,
        extraPrice: 0.0,
        calories: 15,
        protein: 1.2,
        carbs: 2.8,
        fats: 0.3,
        fibre: 1.7,
        isInStock: true,
        maxPortions: 2,
        imagePath: 'assets/images/ingredients/ingredient_baby_spinach.webp',
      ),
      ByosRemoteIngredient(
        id: 'byos-ing-arugula',
        name: 'Hydroponic Arugula',
        categoryKey: 'BASE_GREENS',
        unitOfMeasure: 'g',
        grams: 50,
        extraPrice: 0.0,
        calories: 12,
        protein: 1.3,
        carbs: 1.8,
        fats: 0.3,
        fibre: 0.8,
        isInStock: true,
        maxPortions: 2,
        imagePath: 'assets/images/ingredients/ingredient_baby_spinach.webp',
      ),
      ByosRemoteIngredient(
        id: 'byos-ing-paneer',
        name: 'Herb Grilled Paneer',
        categoryKey: 'PROTEIN',
        unitOfMeasure: 'g',
        grams: 100,
        extraPrice: 60.0,
        calories: 265,
        protein: 18.0,
        carbs: 3.5,
        fats: 20.0,
        fibre: 0.0,
        isInStock: true,
        maxPortions: 2,
        imagePath: 'assets/images/ingredients/addon_cottage_cheese.webp',
      ),
      ByosRemoteIngredient(
        id: 'byos-ing-tofu',
        name: 'Smoked Organic Tofu',
        categoryKey: 'PROTEIN',
        unitOfMeasure: 'g',
        grams: 100,
        extraPrice: 50.0,
        calories: 140,
        protein: 16.0,
        carbs: 2.0,
        fats: 8.0,
        fibre: 1.5,
        isInStock: true,
        maxPortions: 2,
        imagePath: 'assets/images/ingredients/addon_cottage_cheese.webp',
      ),
      ByosRemoteIngredient(
        id: 'byos-ing-edamame',
        name: 'Steamed Edamame Pods',
        categoryKey: 'PROTEIN',
        unitOfMeasure: 'g',
        grams: 80,
        extraPrice: 40.0,
        calories: 95,
        protein: 9.0,
        carbs: 7.0,
        fats: 4.0,
        fibre: 4.0,
        isInStock: true,
        maxPortions: 2,
        imagePath: 'assets/images/ingredients/addon_broccoli.webp',
      ),
      ByosRemoteIngredient(
        id: 'byos-ing-lime-cilantro',
        name: 'Cold-Pressed Lime & Cilantro Dressing',
        categoryKey: 'DRESSING',
        unitOfMeasure: 'ml',
        grams: 30,
        extraPrice: 0.0,
        calories: 60,
        protein: 0.4,
        carbs: 3.0,
        fats: 5.2,
        fibre: 0.2,
        isInStock: true,
        maxPortions: 1,
        imagePath: 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp',
      ),
      ByosRemoteIngredient(
        id: 'byos-ing-coconut-vin',
        name: 'Spices Roots Coconut Vinaigrette',
        categoryKey: 'DRESSING',
        unitOfMeasure: 'ml',
        grams: 30,
        extraPrice: 0.0,
        calories: 85,
        protein: 0.2,
        carbs: 2.1,
        fats: 8.5,
        fibre: 0.0,
        isInStock: true,
        maxPortions: 1,
        imagePath: 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp',
      ),
    ],
  );

  static String get _platformTag {
    if (kIsWeb) return 'WEB';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'IOS';
    return 'ANDROID';
  }

  static String _fallbackCategoryThumb(String code) {
    final c = code.toUpperCase();
    if (c.contains('BASE') || c.contains('GREEN')) {
      return 'assets/images/ingredients/ingredient_baby_spinach.webp';
    }
    if (c.contains('PROTEIN')) {
      return 'assets/images/ingredients/addon_cottage_cheese.webp';
    }
    if (c.contains('VEGGIE') || c.contains('ESSENTIAL')) {
      return 'assets/images/ingredients/ingredient_persian_cucumbers.webp';
    }
    if (c.contains('DRESS')) {
      return 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp';
    }
    if (c.contains('CRUNCH') || c.contains('CHEESE') || c.contains('NUT')) {
      return 'assets/images/ingredients/addon_parmesan.webp';
    }
    return 'assets/images/ingredients/addon_broccoli.webp';
  }

  static String _fallbackIngredientImage(String name, String catCode) {
    final n = name.toLowerCase();
    if (n.contains('spinach')) {
      return 'assets/images/ingredients/ingredient_baby_spinach.webp';
    }
    if (n.contains('romaine') || n.contains('lettuce')) {
      return 'assets/images/ingredients/addon_romaine_hearts.webp';
    }
    if (n.contains('arugula')) {
      return 'assets/images/ingredients/addon_baby_spinach.webp';
    }
    if (n.contains('quinoa')) {
      return 'assets/images/ingredients/ingredient_organic_quinoa.webp';
    }
    if (n.contains('cucumber')) {
      return 'assets/images/ingredients/ingredient_persian_cucumbers.webp';
    }
    if (n.contains('tomato')) {
      return 'assets/images/ingredients/ingredient_cherry_tomatoes.webp';
    }
    if (n.contains('avocado')) {
      return 'assets/images/ingredients/ingredient_hass_avocado.webp';
    }
    if (n.contains('paneer') || n.contains('cottage')) {
      return 'assets/images/ingredients/addon_cottage_cheese.webp';
    }
    if (n.contains('tofu')) {
      return 'assets/images/ingredients/addon_smoked_tofu.webp';
    }
    if (n.contains('edamame')) {
      return 'assets/images/ingredients/addon_steamed_edamame.webp';
    }
    if (n.contains('chicken')) {
      return 'assets/images/ingredients/addon_grilled_chicken.webp';
    }
    if (n.contains('coconut') || n.contains('vinaigrette')) {
      return 'assets/images/ingredients/ingredient_coconut_vinaigrette.webp';
    }
    if (n.contains('cilantro') || n.contains('lime')) {
      return 'assets/images/ingredients/addon_cilantro_lime.webp';
    }
    if (n.contains('parmesan')) {
      return 'assets/images/ingredients/addon_parmesan.webp';
    }
    if (n.contains('feta')) {
      return 'assets/images/ingredients/addon_feta.webp';
    }
    return _fallbackCategoryThumb(catCode);
  }

  static Future<ByosRemoteConfigData> load({SaladovaApiClient? client}) async {
    final api = client ?? SaladovaApiClient();
    final bundle = await api.getByosConfigBundle(platform: _platformTag);
    final baseSaladPrice =
        (bundle['baseSaladPrice'] as num?)?.toDouble() ?? 249.0;
    final rawCategories = (bundle['categories'] as List<dynamic>?) ?? [];

    final categories = <ByosRemoteCategory>[];
    final ingredients = <ByosRemoteIngredient>[];

    for (final rawCat in rawCategories) {
      final catMap = rawCat as Map<String, dynamic>;
      final catModel = ByosCategoryModel.fromJson(catMap);
      final thumb = _fallbackCategoryThumb(catModel.code);
      categories.add(
        ByosRemoteCategory(
          id: catModel.id,
          key: catModel.code,
          label: catModel.name,
          description: (catModel.description != null &&
                  catModel.description!.trim().isNotEmpty)
              ? catModel.description!.trim()
              : 'Select ${catModel.minSelections}–${catModel.maxSelections} option(s).',
          thumbImage: thumb,
          isMandatory: catModel.isMandatory,
          minSelections: catModel.minSelections,
          maxSelections: catModel.maxSelections,
        ),
      );

      final seenIngs = <String>{};
      for (final ing in catModel.ingredients) {
        final dedupeKey = '${catModel.code}::${ing.name.trim().toLowerCase()}';
        if (!seenIngs.add(dedupeKey)) continue;
        final img = (ing.imageUrl != null && ing.imageUrl!.trim().isNotEmpty)
            ? ing.imageUrl!.trim()
            : _fallbackIngredientImage(ing.name, catModel.code);
        ingredients.add(
          ByosRemoteIngredient(
            id: ing.id,
            name: ing.name,
            categoryKey: catModel.code,
            unitOfMeasure: ing.unitOfMeasure,
            grams: ing.standardPortionQty.round(),
            extraPrice: ing.extraPortionPrice,
            calories: ing.calories.round(),
            protein: ing.proteinGrams,
            carbs: ing.carbsGrams,
            fats: ing.fatsGrams,
            fibre: ing.fibreGrams,
            isInStock: ing.isInStock,
            maxPortions: ing.maxPortions,
            imagePath: img,
          ),
        );
      }
    }

    return ByosRemoteConfigData(
      baseSaladPrice: baseSaladPrice,
      categories: categories,
      ingredients: ingredients,
    );
  }
}
