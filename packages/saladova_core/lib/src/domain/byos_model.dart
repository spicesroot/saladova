class ByosIngredientModel {
  final String id;
  final String byosCategoryId;
  final String name;
  final String? description;
  final String? imageUrl;
  final String unitOfMeasure;
  final double standardPortionQty;
  final double portionStep;
  final int maxPortions;
  final double extraPortionPrice;
  final double calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatsGrams;
  final double fibreGrams;
  final bool isInStock;
  final bool isActive;

  const ByosIngredientModel({
    required this.id,
    required this.byosCategoryId,
    required this.name,
    this.description,
    this.imageUrl,
    required this.unitOfMeasure,
    required this.standardPortionQty,
    this.portionStep = 1.0,
    this.maxPortions = 5,
    required this.extraPortionPrice,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatsGrams,
    this.fibreGrams = 0.0,
    this.isInStock = true,
    this.isActive = true,
  });

  factory ByosIngredientModel.fromJson(Map<String, dynamic> json) {
    return ByosIngredientModel(
      id: json['id'] as String,
      byosCategoryId: json['byosCategoryId'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      imageUrl: json['imageUrl'] as String?,
      unitOfMeasure: (json['unitOfMeasure'] as String?) ?? 'g',
      standardPortionQty: double.parse(json['standardPortionQty'].toString()),
      portionStep: double.parse((json['portionStep'] ?? 1.0).toString()),
      maxPortions: (json['maxPortions'] as num?)?.toInt() ?? 5,
      extraPortionPrice: double.parse((json['extraPortionPrice'] ?? 0.0).toString()),
      calories: double.parse(json['calories'].toString()),
      proteinGrams: double.parse(json['proteinGrams'].toString()),
      carbsGrams: double.parse(json['carbsGrams'].toString()),
      fatsGrams: double.parse(json['fatsGrams'].toString()),
      fibreGrams: double.parse((json['fibreGrams'] ?? 0.0).toString()),
      isInStock: json['isInStock'] as bool? ?? true,
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}

class ByosCategoryModel {
  final String id;
  final String code;
  final String name;
  final String? description;
  final int displayOrder;
  final bool isMandatory;
  final int minSelections;
  final int maxSelections;
  final bool isActive;
  final List<ByosIngredientModel> ingredients;

  const ByosCategoryModel({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.displayOrder = 0,
    required this.isMandatory,
    required this.minSelections,
    required this.maxSelections,
    this.isActive = true,
    required this.ingredients,
  });

  factory ByosCategoryModel.fromJson(Map<String, dynamic> json) {
    final ingList = (json['ingredients'] as List<dynamic>?) ?? [];
    return ByosCategoryModel(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isMandatory: json['isMandatory'] as bool? ?? false,
      minSelections: (json['minSelections'] as num?)?.toInt() ?? 0,
      maxSelections: (json['maxSelections'] as num?)?.toInt() ?? 5,
      isActive: json['isActive'] as bool? ?? true,
      ingredients: ingList
          .map((i) => ByosIngredientModel.fromJson(i as Map<String, dynamic>))
          .toList(),
    );
  }
}
