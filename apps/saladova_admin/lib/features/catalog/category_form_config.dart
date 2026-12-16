/// Independent per-category field visibility configuration for Admin Product Form.
/// Every category has its own explicit configuration; unconfigured or future
/// categories fall back to [CategoryFormFieldConfig.standard] without inheriting
/// field removals from any other category.
class CategoryFormFieldConfig {
  final bool showMeasurementType;
  final bool showPackSizes;
  final bool showBaseQuantity;
  final bool showUnitOfMeasure;
  final bool showMinQuantity;
  final bool showMaxQuantity;
  final bool showQuantityStep;
  final bool showConfigurationGroups;
  final bool useSaladsIngredientWorkflow;

  const CategoryFormFieldConfig({
    this.showMeasurementType = true,
    this.showPackSizes = true,
    this.showBaseQuantity = true,
    this.showUnitOfMeasure = true,
    this.showMinQuantity = true,
    this.showMaxQuantity = true,
    this.showQuantityStep = true,
    this.showConfigurationGroups = true,
    this.useSaladsIngredientWorkflow = false,
  });

  /// Safe default configuration for all unconfigured & future categories.
  static const CategoryFormFieldConfig standard = CategoryFormFieldConfig();
}

class CategoryFormRegistry {
  const CategoryFormRegistry._();

  /// Explicit per-category overrides keyed by exact normalized category code.
  static const Map<String, CategoryFormFieldConfig> _overrides = {
    'SALADS': CategoryFormFieldConfig(
      showMeasurementType: false,
      showPackSizes: false,
      showBaseQuantity: false,
      showUnitOfMeasure: false,
      showMinQuantity: false,
      showMaxQuantity: false,
      showQuantityStep: false,
      showConfigurationGroups: false,
      useSaladsIngredientWorkflow: true,
    ),
  };

  /// Returns the independent configuration for [categoryCode], or
  /// [CategoryFormFieldConfig.standard] for all other / future categories.
  static CategoryFormFieldConfig forCategoryCode(String categoryCode) {
    final normalized = categoryCode.trim().toUpperCase();
    return _overrides[normalized] ?? CategoryFormFieldConfig.standard;
  }
}
