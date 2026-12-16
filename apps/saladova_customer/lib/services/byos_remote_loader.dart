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

      final seenIngs = <String>{};
      String firstImg = '';
      for (final ing in catModel.ingredients) {
        if (!ing.isActive || !ing.isInStock) continue;
        final dedupeKey = '${catModel.code}::${ing.name.trim().toLowerCase()}';
        if (!seenIngs.add(dedupeKey)) continue;
        final img = (ing.imageUrl ?? '').trim();
        if (firstImg.isEmpty && img.isNotEmpty) {
          firstImg = img;
        }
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

      categories.add(
        ByosRemoteCategory(
          id: catModel.id,
          key: catModel.code,
          label: catModel.name,
          description: (catModel.description != null &&
                  catModel.description!.trim().isNotEmpty)
              ? catModel.description!.trim()
              : 'Select up to ${catModel.maxSelections} option(s).',
          thumbImage: firstImg,
          isMandatory: catModel.isMandatory,
          minSelections: catModel.minSelections,
          maxSelections: catModel.maxSelections,
        ),
      );
    }

    return ByosRemoteConfigData(
      baseSaladPrice: baseSaladPrice,
      categories: categories,
      ingredients: ingredients,
    );
  }
}
