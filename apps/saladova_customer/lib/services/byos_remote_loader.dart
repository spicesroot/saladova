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

      for (final ing in catModel.ingredients) {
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
