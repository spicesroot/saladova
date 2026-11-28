class ProductModel {
  final String id;
  final String sku;
  final String name;
  final String? description;
  final String? imageUrl;
  final String productType;
  final String measurementType;
  final double basePrice;
  final double baseQuantity;
  final String unitOfMeasure;
  final double minQuantity;
  final double maxQuantity;
  final double quantityStep;

  const ProductModel({
    required this.id,
    required this.sku,
    required this.name,
    this.description,
    this.imageUrl,
    required this.productType,
    required this.measurementType,
    required this.basePrice,
    required this.baseQuantity,
    required this.unitOfMeasure,
    required this.minQuantity,
    required this.maxQuantity,
    required this.quantityStep,
  });

  bool get isCustomIncrement => measurementType == 'CUSTOM_INCREMENT';
  bool get isSpicesRoots => productType == 'SPICES_ROOTS_PRODUCT';

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: json['id'] as String,
      sku: json['sku'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      imageUrl: json['imageUrl'] as String?,
      productType: json['productType'] as String,
      measurementType: (json['measurementType'] as String?) ?? 'FIXED_VARIANT',
      basePrice: double.parse(json['basePrice'].toString()),
      baseQuantity: double.parse((json['baseQuantity'] ?? 1.0).toString()),
      unitOfMeasure: (json['unitOfMeasure'] as String?) ?? 'piece',
      minQuantity: double.parse((json['minQuantity'] ?? 1.0).toString()),
      maxQuantity: double.parse((json['maxQuantity'] ?? 10.0).toString()),
      quantityStep: double.parse((json['quantityStep'] ?? 1.0).toString()),
    );
  }
}
